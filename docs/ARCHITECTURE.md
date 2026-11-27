# Technical Architecture & Reverse-Engineering Notes

This document explains how the **Tenda V12 AC1200 (`V1.0` / `V56.1.1.12`)** firmware is structured, how Realtek's hidden Universal Repeater interfaces work, why ISP fiber routers break client DHCP over NAT25, and how this mod solves every layer cleanly without patching any ELF binaries or kernel code.

---

## 1. Hardware & Stock Firmware Layout

- **SoC:** Realtek `RTL8685SB` (MIPS32 Big-Endian, Linux `3.18.20`, 128 MB RAM)
- **Wi-Fi Radios:**
  - `wlan0` / `wlan0-vxd` — **5 GHz** (`RTL8812F`, 2×2 802.11ac, 866 Mbps PHY)
  - `wlan1` / `wlan1-vxd` — **2.4 GHz** (`RTL8192F`, 2×2 802.11n, 300 Mbps PHY)
- **MTD Flash Partition Table (from kernel cmdline):**
  ```text
  mtdparts=rtkspi:128k@0(boot),128K(HS),128K(CS),128K(config),512K(resv),-(rootfs)
  ```
- **Realtek Luna Web-Upgrade Image Format (`US_V12V1.0re_V56.1.1.12_multi_TDE01.bin`, `7,165,773` bytes):**

| Offset | Length | Contents |
| --- | --- | --- |
| `0x000000` | `0x40` | Realtek Luna `IMGHDR`: magic `0xa0000003` (BE), `start_addr=0x80000000`, `payload_len` (BE u32 @ `0x08`), `run_addr=0x80000000`, 16-bit 1's-complement `ipchksum` (BE u16 @ `0x10`), SPI rootfs base `0xb4100000` (@ `0x3c`) |
| `0x000040` | `0x3ed000` | SquashFS 4.0 XZ rootfs (`-b 131072`, exportable, no-xattr, 4 KB aligned; stock `bytes_used = 0x3ecaf4`) |
| `0x3ed040` | `0x2e86ff` | Raw LZMA-compressed Linux kernel (`5d 00 00 80 ...`) |
| `0x6d573f` | `14` | Model/ISP trailer: `TD_V12_TDE_ISP` |

### Checksum Verification (`cfg_check_image2`)
`configd` validates uploaded firmware in 64-byte (`0x40`) chunks using Realtek's 16-bit Internet checksum (`ipchksum` in `libmib.so`). When initialized with the header checksum field (`hdr[0x10:0x12]`) and folded over the entire payload (`rootfs + kernel`), a valid image must evaluate to **`0x0000`**.

### Preserving Exact `0x3ed000` Alignment (`delta = 0 bytes`)
`tar2sqfs` packs small (`< 128 KB`) files into 128 KB XZ fragment blocks in tar stream order. By co-locating a small subset of `< 128 KB` ELF shared libraries from `/lib/` next to `/bin/` ELF binaries (100% lossless — identical file contents, modes, UIDs/GIDs, symlinks, and `/dev` nodes), XZ dictionary efficiency improves enough to absorb all added mod files and keep `bytes_used` inside `0x3ec001..0x3ed000`. As a result:
- `rootfs_mod.sqfs` is **naturally** `0x3ed000` bytes (exact stock alignment),
- `kernel.lzma` remains at **exact stock offset `0x3ed040`**, and
- the output `.bin` is **byte-for-byte identical in length** (`7,165,773` bytes) to the official stock firmware.

---

## 2. Unlocking Realtek's Hidden `boa` Universal Repeater API

Disassembling `/bin/boa` and `/lib/libmib.so` revealed that Tenda left the full Realtek VXD Universal Repeater handlers compiled and registered, with several undocumented parameter quirks:

1. **`POST /boaform/formWlEncrypt` (VXD Client Security):**
   - `wpaSSID="5"` targets the virtual repeater client interface (`wlanX-vxd`, index 5 in `MIB_MBSSIB_TBL`).
   - `security_method`: `0` (Open), `2` (WPA-PSK), `4` (WPA2-PSK), `6` (WPA/WPA2-PSK).
   - **Critical quirk:** `formWlEncrypt` rejects WPA2-PSK requests unless `dotIEEE80211W="0"` and `sha256="0"` are explicitly sent alongside `wpaAuth="psk"`, `pskFormat="0"`, `pskValue=<password>`, and the cipher flags (`wpa2ciphersuite_a="1"` / `wpa2ciphersuite_t="1"`).
2. **`POST /boaform/formWlanSetup` (Enable/Disable VXD Repeater):**
   - `wlan_idx="0"` = 5 GHz (`wlan0-vxd`), `wlan_idx="1"` = 2.4 GHz (`wlan1-vxd`).
   - `repeaterEnabled="ON"`, `repeaterSSID=<ssid>`, `chan="0"` (Auto channel so the radio follows the upstream AP).
   - `band` expects `MIB_WLAN_BAND - 1` (`"75"` for 5 GHz `76-1`, `"10"` for 2.4 GHz `11-1`).
   - Before enabling one band, the UI explicitly disables `1 - wlan_idx` (`repeaterEnabled=""`) to prevent dual-band L2 bridge loops.
3. **`GET /boaform/wlanApScanList` Band-Tagging Quirk:**
   - Tenda's `wifiGetScanResults` mislabels some Wi-Fi 6 2.4 GHz APs as `wlanBand=1` (5 GHz). Since `wlanApScanList` outputs 5 GHz scan results first followed by 2.4 GHz results, `universalRepeater.asp` tracks the band transition cleanly so 2.4 GHz and 5 GHz badges stay accurate.
4. **Error Parsing Without Self-Match:**
   - On success, `boa` redirects back to `submit-url` (`/universalRepeater.asp`). On validation errors, it renders `<blockquote><h4>...</h4></blockquote>`. The UI extracts errors strictly via a split regex (`"<block"+"quote>\\s*<h"+"4>([\\s\\S]*?)<\\/h"+"4>"`) so the script never false-matches its own source text.

---

## 3. Why Client DHCP Fails Over ISP ONT NAT25 Bridges — And Our Zero-Double-NAT Solution

### The Root Cause
In Universal Repeater mode, `wlan0-vxd` / `wlan1-vxd` bridges LAN/Wi-Fi clients (`br0`) over a standard 3-address 802.11 STA link using Realtek **NAT25** (`nat25_disable=0`, `dhcp_bcst_disable=0`), which rewrites Layer-2 source MAC addresses to `wlanX-vxd`'s MAC while maintaining an IP↔MAC translation table.

- Unicast ARP, ICMP, TCP, and UDP flow cleanly through NAT25 at full wire speed (**~627 Mbps**, **2–3 ms**).
- However, many modern ISP ONTs drop or misroute **DHCP OFFER/ACK** responses when a downstream client's BOOTP `chaddr` differs from the Wi-Fi STA MAC (`wlanX-vxd`), causing PCs and phones behind the repeater to time out with `169.254.x.x` APIPA addresses unless static IPs are manually configured.

### The v4 Automatic Solution (`/etc/scripts/repeater_auto.sh`)
Instead of forcing double-NAT (which adds CPU overhead, breaks LAN discovery, and caps throughput), `repeater_auto.sh` keeps **100% Layer-2 wire-speed NAT25 bridging** while solving DHCP cleanly at the bridge boundary:

1. **Association Monitoring:** Polls `/proc/wlan0-vxd/sta_info` and `/proc/wlan1-vxd/sta_info` for `active: [1-9]` and tracks `(interface, BSSID)` via `/proc/wlanX-vxd/mib_bssdesc`. Switching upstream routers automatically triggers re-discovery.
2. **Bridge-Level DHCP Isolation (`ebtables`):**
   Because `/etc/ethertypes` and `/etc/protocols` are absent in stock rootfs, rules use numeric protocol IDs matching `libmib.so`:
   ```sh
   ebtables -I INPUT   -i wlanX-vxd -p 0x0800 --ip-proto 17 --ip-dport 67 -j DROP
   ebtables -I OUTPUT  -o wlanX-vxd -p 0x0800 --ip-proto 17 --ip-sport 67 -j DROP
   ebtables -I FORWARD -o wlanX-vxd -p 0x0800 --ip-proto 17 --ip-dport 67 -j DROP
   ebtables -I FORWARD -i wlanX-vxd -p 0x0800 --ip-proto 17 --ip-sport 67 -j DROP
   ```
   Look at the port symmetry (`client→server: 68→67`, `server→client: 67→68`):
   - Local clients' DHCP requests (`FORWARD -o wlanX-vxd dport 67`) never leak upstream.
   - Tenda's local DHCP replies (`OUTPUT -o wlanX-vxd sport 67`) never leak upstream.
   - Upstream clients (`INPUT -i wlanX-vxd dport 67`) never hit Tenda's local DHCP server.
   - Upstream server broadcasts (`FORWARD -i wlanX-vxd sport 67`) never race local clients.
   - **Yet Tenda's own `udhcpc` probe (`OUTPUT dport 67` / `INPUT sport 67`) passes cleanly to the upstream router!**
3. **Upstream Discovery & IP Conflict Avoidance:**
   - Runs a one-shot `udhcpc -i br0 -n -q` with a non-destructive probe script (`/var/run/rp_probe.sh` — never zeroes `br0` on `deconfig`) to capture upstream `router`, `subnet`, and `dns`.
   - If the upstream router ignores `udhcpc`, falls back to ICMP probing `.1` across the current subnet and common ISP subnets (`192.168.1.1`, `192.168.0.1`, `192.168.2.1`, `192.168.100.1`, `10.0.0.1`).
   - If Tenda's `br0` IP collides with the upstream gateway or sits in a different subnet, moves `br0` to `<prefix>.250` (or `.249` if the gateway is `.250`) and commits `LAN_IP_ADDR`, `LAN_SUBNET`, and `DHCP_MODE=0` via `/bin/mib`.
4. **Isolated Local DHCP Server (`dnsmasq --port=0`):**
   - Launches `/bin/dnsmasq --port=0 --user=root --interface=br0 --bind-interfaces` (DNS disabled → zero conflict with Tenda's stock DNS `dnsmasq` on port 53; separate PID file `/var/run/rp_dhcp.pid`).
   - Leases `<prefix>.201`–`<prefix>.248` (`12h`, `--dhcp-authoritative`) with **`--dhcp-option=3,<UP_GW>`** (direct upstream gateway!) and **`--dhcp-option=6,<UP_DNS>,8.8.8.8`**.
   - Before offering any address, `dnsmasq` automatically ICMP-pings the candidate IP across `br0` (including upstream via `wlanX-vxd`) to guarantee zero IP collisions with devices directly connected to the upstream router.
5. **Anti-Lockout & Clean Teardown:**
   - If Repeater is enabled in MIB (`REPEATER_ENABLED1=1` or `REPEATER_ENABLED2=1`) but unassociated for 3 checks (~12s debounce), starts a `2m` temporary fallback DHCP pool pointing to Tenda's local IP so the admin UI remains reachable.
   - When Repeater is disabled, stops `rp_dhcp`, removes all 8 `ebtables` rules, cleans `/var/run/rp_auto.state`, and restores stock `udhcpd` when `DHCP_MODE=2`.
