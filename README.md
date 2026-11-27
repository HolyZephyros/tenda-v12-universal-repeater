# Tenda V12 AC1200 — Automatic Universal Repeater Mod

![Hardware](https://img.shields.io/badge/Hardware-Tenda%20V12%20V1.0%20(AC1200)-ff7d00)
![Base Firmware](https://img.shields.io/badge/Base%20FW-V56.1.1.12-blue)
![Languages](https://img.shields.io/badge/Web%20UI-English%20%7C%20T%C3%BCrk%C3%A7e-28a745)
![License](https://img.shields.io/badge/License-MIT-lightgrey)

**English** | **[Türkçe Rehber (README.tr.md)](README.tr.md)** | **[Technical Deep-Dive (docs/ARCHITECTURE.md)](docs/ARCHITECTURE.md)**

Unlock true **WDS-free Universal Repeater (Wi-Fi Client + Local AP + 4-Port Gigabit Ethernet Bridge)** with **100% automatic plug-and-play IP & DHCP** on the **Tenda V12 AC1200 (`V1.0`)** modem router — without modifying the Linux kernel or breaking native Web UI firmware upgrades.

---

## Why This Mod Exists

Out of the box, the Tenda V12 AC1200 (`V56.1.1.12`) only exposes legacy **WDS Repeating** in its Web UI. Modern ISP fiber routers (Wi-Fi 6/7 ONTs, Mesh systems, phone hotspots) almost never support WDS, leaving the Tenda V12 unable to bridge wirelessly to them.

Under the hood, however, Tenda's Realtek `RTL8685SB` + `RTL8192F` (2.4 GHz) + `RTL8812F` (5 GHz) firmware **already compiles full Universal Repeater support** (`wlan0-vxd` & `wlan1-vxd` with NAT25 MAC translation) inside both the kernel and `boa` web server — it was simply hidden from the UI.

This project cleanly unlocks that native engine and wraps it with an automated bridge/DHCP daemon so the Tenda V12 behaves just like a plug-and-play router/extender: **pick a 5 GHz or 2.4 GHz Wi-Fi network, enter the password, and every device connecting via Ethernet or Wi-Fi gets online automatically with zero manual IP configuration.**

---

## Key Features

- **WDS-Free Universal Repeater (5 GHz & 2.4 GHz):** Connects as a standard WPA/WPA2-PSK client (`wlan0-vxd` / `wlan1-vxd`) to **any** upstream Wi-Fi router while simultaneously broadcasting local 2.4 GHz / 5 GHz Wi-Fi and bridging all 4 Gigabit Ethernet LAN ports.
- **100% Automatic Plug-and-Play Networking (`repeater_auto.sh`):**
  - Automatically disables the opposite band's repeater when connecting to prevent Layer-2 bridge loops.
  - Automatically discovers the upstream router's subnet, default gateway (`192.168.1.1`, `192.168.0.1`, `10.0.0.1`, etc.), and DNS via `udhcpc` probe (with automatic ICMP ping fallback).
  - Automatically resolves IP conflicts: if both routers use `192.168.1.1`, Tenda moves its own management UI to **`192.168.1.250`** and persists the change.
  - Isolates DHCP (UDP 67/68) on `wlan0-vxd` / `wlan1-vxd` with `ebtables` (zero DHCP leakage onto the upstream network!) and runs an isolated local `dnsmasq --port=0` DHCP server (`.201–.248`) that hands every Ethernet and Wi-Fi client the **direct upstream gateway** — bypassing ISP ONT NAT25 DHCP-offer drops while keeping **zero double-NAT** wire-speed L2 bridging.
  - **Anti-Lockout Safeguard:** If the upstream Wi-Fi goes down or a wrong password is entered, Tenda automatically spins up a short-lease temporary local DHCP server so you can always access the admin UI and fix settings.
  - **Clean Restore:** Clicking **Disable** turns off the repeater, removes `ebtables` rules, and automatically restores standard router DHCP.
- **Dedicated Sidebar Menu (`Mod Tools` / `Mod Araçları`):** Placed cleanly below **Statistics** with **Universal Repeater** and **Telnet**.
- **Bilingual Web UI (English & Turkish):** Automatically follows Tenda's built-in top-right language dropdown (`English` ↔ `Türkçe`).
- **Lossless, Byte-Exact Repack (`delta = 0 bytes`):** Leaves the stock LZMA kernel 100% untouched at its exact original flash offset (`0x3ed040`), preserves all UNIX permissions/UIDs/GIDs/symlinks/`/dev` nodes, and verifies the exact Realtek `0xa0000003` checksum (`cfg_check_image2 == 0x0000`).

---

## How Traffic Flows

```mermaid
flowchart LR
    ISP["Upstream Fiber / Wi-Fi Router\n(e.g. 192.168.1.1)"] <-->|"5 GHz or 2.4 GHz\nWPA2-PSK (No WDS)"| VXD["wlan0-vxd / wlan1-vxd\nRealtek NAT25 Bridge"]
    VXD <-->|"ebtables isolates\nUDP 67/68 only"| BR0["Tenda V12 Bridge (br0)\nAdmin IP: .250\ndnsmasq --port=0 (.201-.248)"]
    BR0 <-->|"~627 Mbps / 2-3 ms\nAuto DHCP (GW=.1)"| ETH["4x Gigabit Ethernet\n(PC, Console, Switch)"]
    BR0 <-->|"~200-280 Mbps (5G)\n~70 Mbps (2.4G)\nAuto DHCP (GW=.1)"| WIFI["Tenda Local Wi-Fi AP\n(Phones, Laptops, IoT)"]
```

---

## Real-World Benchmarks

Measured live on a **Tenda V12 AC1200 (`V1.0` / Board `V1.1`)** wirelessly bridged to a Gigabit fiber router:

| Client Connection | Upstream Backhaul | Measured Throughput | Ping to Upstream GW | Notes |
| --- | --- | --- | --- | --- |
| **Gigabit Ethernet LAN** | 5 GHz (`wlan0-vxd`) | **~627 Mbps** | **2–3 ms** | ~97% of real-world 866 Mbps AC1200 ceiling |
| **Tenda 5 GHz Wi-Fi AP** | 5 GHz (`wlan0-vxd`) | **~200–280 Mbps** | **4–6 ms** | Single 5 GHz radio shares airtime (half-duplex) |
| **Gigabit Ethernet LAN** | 2.4 GHz (`wlan1-vxd`) | **~70 Mbps** | **3–4 ms** | Standard 2.4 GHz 2x2 real-world throughput |

---

## Repository Structure

```text
tenda-v12-universal-repeater/
├── patch_firmware.py              # Standalone cross-platform CLI firmware patcher & verifier
├── mod_files/
│   ├── universalRepeater.asp      # Bilingual (EN/TR) Universal Repeater Web UI
│   └── repeater_auto.sh           # Automatic bridge, gateway discovery, ebtables & DHCP daemon
├── docs/
│   └── ARCHITECTURE.md            # Deep-dive reverse-engineering & firmware layout notes
├── README.md                      # English documentation (this file)
├── README.tr.md                   # Full Turkish documentation
├── LICENSE                        # MIT License
└── .gitignore                     # Keeps stock/patched .bin files out of Git
```

### What Gets Modified Inside the Router Firmware

Only **7 files** are touched inside the SquashFS root filesystem (`sqfsdiff` verified); the Linux kernel and all router binaries (`boa`, `libmib.so`, `configd`, etc.) remain **100% stock**:

| Router Path | Action | Purpose |
| --- | --- | --- |
| `/home/httpd/web/universalRepeater.asp` | Added (`0775`) | Bilingual (EN/TR) scanner, status table, live auto-DHCP banner, 1-click connect/disable |
| `/home/httpd/web/rp_state.txt` | Symlink (`0777`) | Points to `/var/run/rp_auto.state` so Web UI shows live gateway, DHCP pool & admin IP |
| `/home/httpd/web/index.html` | Modified | Adds **Mod Tools** collapsible tab under **Statistics** (`Universal Repeater` + `Telnet`) |
| `/home/httpd/web/lang/tr/lang.json` | Modified | Adds `"Mod Tools": "Mod Araçları"` for native Turkish menu translation |
| `/etc/scripts/repeater_auto.sh` | Added (`0755`) | Lightweight POSIX `ash` daemon managing NAT25, upstream probe, IP conflict fix, `ebtables`, and `dnsmasq --port=0` |
| `/etc/rc` | Modified | Launches `/etc/scripts/repeater_auto.sh >/dev/null 2>&1 &` at boot |
| `/etc/buildsfversion` | Modified | Updates firmware version label to `V56.1.1.12-Mod4` |

---

## Compatibility & Safety Notice

- **Supported Hardware:** Tenda V12 AC1200 (**Hardware Revision `V1.0`**, RTL8685SB + RTL8192F + RTL8812F)
- **Required Base Firmware:** `US_V12V1.0re_V56.1.1.12_multi_TDE01.bin`

> **Important Warnings:**
> 1. **Do NOT flash** this build on any other Tenda model or hardware revision (`V2.0`, etc.).
> 2. **Always flash through Tenda's Web UI** (`System Settings → Firmware Upgrade`). **NEVER** write a Web-upgrade `.bin` directly onto SPI flash with a CH341A / external programmer (Web images do not contain the bootloader, HS/CS calibration, or config partitions).
> 3. Firmware modification is performed strictly at your own risk.

---

## Download (Ready-to-Flash) vs. Build Yourself

### Option A — Quick Download (Recommended for Most Users)

Download the pre-built, hardware-verified bilingual (EN/TR) firmware directly from **[GitHub Releases (v4.0)](https://github.com/HolyZephyros/tenda-v12-universal-repeater/releases/latest)**:

- **File:** `Tenda_V12_V1.0_V56.1.1.12_UniversalRepeater_Mod_v4.bin` (`7,165,773` bytes)
- **SHA256:** `9f32e29df70dd16f979cfc296093a930b9d294c6846b810db077112253b77d79`

Then skip straight to **[Flashing & First-Time Setup](#flashing--first-time-setup)**.

### Option B — Build Reproducibly Yourself (`patch_firmware.py`)

### 1. Install Prerequisites

- **Python 3.8+** (standard library only — no `pip` packages required!)
- **`squashfs-tools-ng`** (`sqfs2tar`, `tar2sqfs`, and optionally `sqfsdiff`):
  - **Ubuntu / Debian:**
    ```bash
    sudo apt update && sudo apt install squashfs-tools-ng
    ```
  - **Arch Linux:**
    ```bash
    sudo pacman -S squashfs-tools-ng
    ```
  - **Windows:**
    Download the latest `squashfs-tools-ng-*-mingw64.zip` from [AgentD/squashfs-tools-ng releases](https://github.com/AgentD/squashfs-tools-ng/releases) and extract its `bin/` folder (e.g. `C:\tools\squashfs-tools-ng\bin`).

### 2. Clone the Repository & Patch Your Stock Firmware

```bash
git clone https://github.com/HolyZephyros/tenda-v12-universal-repeater.git
cd tenda-v12-universal-repeater
```

Place your official stock `US_V12V1.0re_V56.1.1.12_multi_TDE01.bin` into the directory and run:

- **Linux / macOS:**
  ```bash
  python3 patch_firmware.py US_V12V1.0re_V56.1.1.12_multi_TDE01.bin -o Tenda_V12_UniversalRepeater_Mod.bin
  ```
- **Windows (PowerShell / CMD):**
  ```powershell
  python patch_firmware.py US_V12V1.0re_V56.1.1.12_multi_TDE01.bin --sqtools C:\tools\squashfs-tools-ng\bin -o Tenda_V12_UniversalRepeater_Mod.bin
  ```

### 3. Verify the Build Output

Before flashing, verify your terminal shows **all** of these checks passing:
```text
[CHECK] Stock firmware verified: size=7165773B, csum=0x0000, sqfs=0x3ed000 (used=0x3ecaf4), kernel=0x2e86ff
...
  Size:        7165773 bytes (delta=+0B)
  Kernel offs: 0x3ed040 (stock: 0x3ed040)
  Checksum:    0x432b -> cfg_check_image2=0x0000 (PASS)
=== PATCH & VERIFICATION PASSED! ===
```

---

## Flashing & First-Time Setup

1. Connect your PC to Tenda V12 via Ethernet (recommended) and open **`http://192.168.1.1`**.
2. Navigate to **System Settings → Firmware Upgrade** and upload `Tenda_V12_UniversalRepeater_Mod.bin`.
3. Wait **~90 seconds** while the router flashes and reboots (do not unplug power!).
4. Hard-refresh the browser (`Ctrl+F5`). You will see a new **`Mod Tools`** tab directly below **Statistics** (or **`Mod Araçları`** when switched to Türkçe).
5. Open **Mod Tools → Universal Repeater**:
   - Click **Scan Wi-Fi**.
   - Click **Select** on your desired **5 GHz** (recommended for maximum speed) or **2.4 GHz** upstream router.
   - Enter the upstream Wi-Fi password and click **Save & Connect**.
6. Wait **~10–15 seconds**:
   - If your upstream router is `192.168.1.1`, Tenda automatically switches its admin IP to **`http://192.168.1.250`** (on `192.168.0.1` → `192.168.0.250`, on `10.0.0.1` → `10.0.0.250`, etc.).
   - Reconnect or renew DHCP on your PC/phone — you will automatically receive an IP in `.201–.248` with direct internet access!
   - The green banner at the top of **Universal Repeater** confirms:
     `Auto Mode Active (Wi-Fi & Ethernet Ready) — Gateway: 192.168.1.1 | Pool: 192.168.1.201-192.168.1.248 | Admin: 192.168.1.250`

---

## FAQ & Troubleshooting

<details>
<summary><b>Why do I get ~600+ Mbps on Ethernet but ~200–280 Mbps on Tenda's 5 GHz Wi-Fi?</b></summary>

The Tenda V12 has a single 5 GHz radio (`RTL8812F`). Over Ethernet, the 5 GHz radio dedicates 100% of its airtime to the upstream router. When a phone connects to Tenda's 5 GHz Wi-Fi while Tenda is also repeating 5 GHz, the same radio must receive and retransmit on the same channel (half-duplex), naturally halving throughput to ~200–280 Mbps. Ping only increases by ~2–4 ms (not 2×).
</details>

<details>
<summary><b>What if I type the wrong Wi-Fi password or the upstream router loses power?</b></summary>

You will not be locked out. After ~12 seconds without an upstream association, `repeater_auto.sh` starts a temporary local DHCP server (`2m` lease) on Tenda's current LAN IP so you can open `http://192.168.1.250` (or `http://192.168.1.1`), fix the password, and reconnect.
</details>

<details>
<summary><b>How do I switch back to normal standalone modem/router mode?</b></summary>

Open **Mod Tools → Universal Repeater** and click **Disable** next to the active band. The router automatically disables the repeater, removes `ebtables` DHCP isolation rules, and re-enables Tenda's standard DHCP server.
</details>

<details>
<summary><b>How do I revert completely to stock Tenda firmware?</b></summary>

Simply upload the untouched official `US_V12V1.0re_V56.1.1.12_multi_TDE01.bin` through **System Settings → Firmware Upgrade**.
</details>

---

## License

Released under the [MIT License](LICENSE).  
Tenda® is a registered trademark of Shenzhen Tenda Technology Co., Ltd. This is an independent community project; flash at your own risk.
