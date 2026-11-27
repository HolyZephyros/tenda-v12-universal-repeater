#!/usr/bin/env python3
"""
Tenda V12 AC1200 (V1.0 / V56.1.1.12) Universal Repeater & Auto-DHCP Firmware Patcher.

Losslessly patches an official Tenda V12 stock firmware (.bin) using squashfs-tools-ng
(sqfs2tar / tar2sqfs / sqfsdiff), preserving the untouched LZMA kernel at its exact
original flash offset, all UNIX permissions/UIDs/GIDs/symlinks/device nodes, and
recomputing the exact Realtek Luna 0xa0000003 header checksum (cfg_check_image2 == 0x0000).
"""

import argparse
import hashlib
import io
import json
import os
import re
import shutil
import struct
import subprocess
import sys
import tarfile
import tempfile

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
MOD_DIR = os.path.join(SCRIPT_DIR, "mod_files")
EXPECTED_TRAILER = b"TD_V12_TDE_ISP"
MOD_VERSION = b"V56.1.1.12-Mod4\r\n"


def rtk_ipchksum_chunk(buf: bytes, init: int = 0) -> int:
    """Exact Realtek ipchksum matching libmib.so & configd cfg_check_image2."""
    s = init & 0xFFFF
    n = len(buf)
    i = 0
    while i + 1 < n:
        s += (buf[i] << 8) | buf[i + 1]
        if s & 0x80000000:
            s = (s & 0xFFFF) + (s >> 16)
        i += 2
    if i < n:
        s += (buf[i] << 8) & 0xFFFF
    while s >> 16:
        s = (s & 0xFFFF) + (s >> 16)
    if s == 0xFFFF:
        s = 0
    return s & 0xFFFF


def rtk_verify_image(fw_bytes: bytes):
    if len(fw_bytes) < 0x80:
        raise ValueError("Input file is too small to be a valid Tenda V12 firmware.")
    hdr = fw_bytes[:0x40]
    magic, _start_addr, payload_len, _run_addr = struct.unpack(">IIII", hdr[:16])
    csum_hdr = struct.unpack(">H", hdr[0x10:0x12])[0]
    if magic != 0xA0000003:
        raise ValueError(f"Unsupported firmware magic: 0x{magic:08x} (expected 0xa0000003)")
    payload = fw_bytes[0x40 : 0x40 + payload_len]
    if len(payload) != payload_len:
        raise ValueError("Truncated firmware payload.")
    cs = csum_hdr
    for pos in range(0, len(payload), 0x40):
        cs = rtk_ipchksum_chunk(payload[pos : pos + 0x40], cs)
    trailer = fw_bytes[0x40 + payload_len :]
    return cs, payload, trailer


def rtk_compute_header_csum(payload: bytes) -> int:
    cs = 0
    for pos in range(0, len(payload), 0x40):
        cs = rtk_ipchksum_chunk(payload[pos : pos + 0x40], cs)
    return (~cs) & 0xFFFF


def find_tool(name: str, sqtools_dir: str | None) -> str | None:
    candidates = [name, f"{name}.exe"] if os.name == "nt" else [name]
    if sqtools_dir:
        for c in candidates:
            p = os.path.join(sqtools_dir, c)
            if os.path.isfile(p):
                return p
    for c in candidates:
        found = shutil.which(c)
        if found:
            return found
    return None


def read_lf(path: str) -> bytes:
    return open(path, "rb").read().replace(b"\r\n", b"\n")


def patch_index_html(orig_bytes: bytes) -> bytes:
    orig_str = orig_bytes.decode("utf-8")
    stats_anchor = (
        '                <ul class="menu-group collapse" role="menu" id="statistics">\r\n'
        '                    <li><a href="#stats.asp">Interface</a></li>\r\n'
        '                    <li><a href="#/admin/adsl-stats.asp">DSL</a></li>\r\n'
        '                </ul>'
    )
    if stats_anchor not in orig_str:
        # Fallback for LF line endings
        stats_anchor_lf = stats_anchor.replace("\r\n", "\n")
        if stats_anchor_lf not in orig_str:
            raise ValueError("Could not locate Statistics menu anchor in index.html.")
        stats_anchor = stats_anchor_lf
        nl = "\n"
    else:
        nl = "\r\n"

    modtools_block = (
        f"{nl}{nl}"
        f'                <div class="list-group-item modtools" data-toggle="collapse" data-target="#modtools">{nl}'
        f'                    <i class="icon icon-setting"></i>{nl}'
        f'                    <span>Mod Tools</span>{nl}'
        f'                    <i class="icon icon-down"></i>{nl}'
        f'                </div>{nl}'
        f'                <ul class="menu-group collapse" role="menu" id="modtools">{nl}'
        f'                    <li><a href="#universalRepeater.asp">Universal Repeater</a></li>{nl}'
        f'                    <li><a href="#telnet.html">Telnet</a></li>{nl}'
        f'                </ul>'
    )
    return orig_str.replace(stats_anchor, stats_anchor + modtools_block, 1).encode("utf-8")


def patch_tr_lang(orig_bytes: bytes) -> bytes:
    txt = orig_bytes.decode("utf-8")
    if '"Mod Tools"' in txt:
        return orig_bytes
    idx = txt.rfind("}")
    if idx == -1:
        raise ValueError("Unexpected format in lang/tr/lang.json")
    before = txt[:idx].rstrip()
    sep = "," if not before.endswith(",") else ""
    patched = before + sep + '\n  "Mod Tools": "Mod Araçları"\n}\n'
    # Validate JSON integrity
    json.loads(patched)
    return patched.encode("utf-8")


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Patch official Tenda V12 V1.0 (V56.1.1.12) stock firmware with automatic Universal Repeater & Telnet menu."
    )
    parser.add_argument("input_bin", help="Path to official stock Tenda V12 .bin firmware")
    parser.add_argument(
        "-o",
        "--output",
        default="Tenda_V12_V1.0_V56.1.1.12_UniversalRepeater_Mod_v4.bin",
        help="Output patched firmware path",
    )
    parser.add_argument(
        "--sqtools",
        default=None,
        help="Optional directory containing sqfs2tar, tar2sqfs, and sqfsdiff binaries",
    )
    parser.add_argument(
        "--allow-size-change",
        action="store_true",
        help="Allow modified SquashFS to differ from exact stock 4KB-aligned size (not recommended)",
    )
    args = parser.parse_args()

    sqfs2tar = find_tool("sqfs2tar", args.sqtools)
    tar2sqfs = find_tool("tar2sqfs", args.sqtools)
    sqfsdiff = find_tool("sqfsdiff", args.sqtools)
    if not sqfs2tar or not tar2sqfs:
        print(
            "ERROR: squashfs-tools-ng (sqfs2tar & tar2sqfs) not found.\n"
            "Install squashfs-tools-ng or pass --sqtools <path-to-bin-dir>.",
            file=sys.stderr,
        )
        return 1

    # 1. Verify stock input firmware
    orig_fw = open(args.input_bin, "rb").read()
    orig_cs, orig_payload, orig_trailer = rtk_verify_image(orig_fw)
    if orig_cs != 0:
        raise ValueError(f"Stock firmware checksum verification failed: 0x{orig_cs:04x}")
    if orig_trailer != EXPECTED_TRAILER:
        raise ValueError(f"Unexpected firmware trailer {orig_trailer!r} (expected {EXPECTED_TRAILER!r})")
    if orig_payload[:4] != b"hsqs":
        raise ValueError("SquashFS magic 'hsqs' not found at offset 0x40.")

    sb_orig = struct.unpack("<IIIIIHHHHHHQQQQQQQQ", orig_payload[:96])
    orig_bytes_used = sb_orig[12]
    orig_sqfs_size = (orig_bytes_used + 0xFFF) & ~0xFFF
    orig_sqfs_bytes = orig_payload[:orig_sqfs_size]
    kern_bytes = orig_payload[orig_sqfs_size:]
    if kern_bytes[:4] != b"\x5d\x00\x00\x80":
        raise ValueError(
            f"LZMA kernel header not found at expected offset 0x{0x40 + orig_sqfs_size:06x}!"
        )

    print(
        f"[CHECK] Stock firmware verified: size={len(orig_fw)}B, csum=0x0000, "
        f"sqfs=0x{orig_sqfs_size:x} (used=0x{orig_bytes_used:x}), kernel=0x{len(kern_bytes):x}"
    )

    # 2. Load mod files
    ur_asp = open(os.path.join(MOD_DIR, "universalRepeater.asp"), "rb").read()
    rp_auto_sh = read_lf(os.path.join(MOD_DIR, "repeater_auto.sh"))
    assert b"\r" not in rp_auto_sh, "CR line endings found in repeater_auto.sh!"
    assert not re.search(
        r"<blockquote>\s*<h4>([\s\S]*?)</h4>", ur_asp.decode("utf-8"), re.I
    ), "Error regex self-match detected in universalRepeater.asp!"

    with tempfile.TemporaryDirectory(prefix="tenda_v12_mod_") as tmp:
        orig_sqfs_path = os.path.join(tmp, "rootfs_orig.sqfs")
        orig_tar_path = os.path.join(tmp, "rootfs_orig.tar")
        mod_tar_path = os.path.join(tmp, "rootfs_mod.tar")
        mod_sqfs_path = os.path.join(tmp, "rootfs_mod.sqfs")

        with open(orig_sqfs_path, "wb") as f:
            f.write(orig_sqfs_bytes)

        # 3. Losslessly convert original SquashFS -> POSIX tar
        print("[STEP 1] Unpacking stock SquashFS via sqfs2tar...")
        with open(orig_tar_path, "wb") as out_t:
            r = subprocess.run([sqfs2tar, orig_sqfs_path], stdout=out_t, stderr=subprocess.PIPE)
            if r.returncode != 0:
                raise RuntimeError(f"sqfs2tar failed: {r.stderr.decode('utf-8', 'ignore')}")

        # 4. Patch POSIX tar entries while preserving 100% of metadata, symlinks & /dev nodes
        print("[STEP 2] Applying Universal Repeater & Mod Tools patches...")
        replaced = set()
        with tarfile.open(orig_tar_path, "r") as tin:
            members = tin.getmembers()
            items = []
            if not any(m.name in (".", "./", "") for m in members):
                dot = tarfile.TarInfo(".")
                dot.type = tarfile.DIRTYPE
                dot.mode, dot.uid, dot.gid = 0o775, 993, 993
                dot.mtime = members[0].mtime if members else 0
                items.append((dot, None))

            def mk_file(path, data, ref, mode=None):
                ti = tarfile.TarInfo(path)
                ti.mode = mode if mode is not None else ref.mode
                ti.uid, ti.gid, ti.mtime, ti.size = ref.uid, ref.gid, ref.mtime, len(data)
                return (ti, data)

            added_web = False
            added_sh = False
            for m in members:
                norm = m.name.lstrip("./")
                if norm == "home/httpd/web/index.html":
                    mod_idx = patch_index_html(tin.extractfile(m).read())
                    items.append(mk_file(m.name, mod_idx, m))
                    replaced.add(norm)
                elif norm == "home/httpd/web/lang/tr/lang.json":
                    mod_tr = patch_tr_lang(tin.extractfile(m).read())
                    items.append(mk_file(m.name, mod_tr, m))
                    replaced.add(norm)
                elif norm == "home/httpd/web/basicSettings.asp":
                    items.append((m, tin.extractfile(m).read()))
                    items.append(mk_file("home/httpd/web/universalRepeater.asp", ur_asp, m, mode=0o775))
                    sym = tarfile.TarInfo("home/httpd/web/rp_state.txt")
                    sym.type = tarfile.SYMTYPE
                    sym.linkname = "/var/run/rp_auto.state"
                    sym.mode = 0o777
                    sym.uid, sym.gid, sym.mtime = m.uid, m.gid, m.mtime
                    items.append((sym, None))
                    added_web = True
                elif norm == "etc/buildsfversion":
                    items.append(mk_file(m.name, MOD_VERSION, m))
                    replaced.add(norm)
                elif norm == "etc/rc":
                    orig_rc = tin.extractfile(m).read().replace(b"\r\n", b"\n")
                    mod_rc = orig_rc.rstrip(b"\n") + b"\n/etc/scripts/repeater_auto.sh >/dev/null 2>&1 &\n"
                    items.append(mk_file(m.name, mod_rc, m))
                    replaced.add(norm)
                    items.append(mk_file("etc/scripts/repeater_auto.sh", rp_auto_sh, m, mode=0o755))
                    added_sh = True
                else:
                    items.append((m, tin.extractfile(m).read() if m.isfile() else None))

            if not (added_web and added_sh):
                raise RuntimeError("Missing expected anchor files in stock rootfs.")

        print(f"  Modified: {sorted(replaced)}")
        print("  Added:    ['etc/scripts/repeater_auto.sh', 'home/httpd/web/rp_state.txt', 'home/httpd/web/universalRepeater.asp']")

        # 5. Repack SquashFS 4.0 XZ (128KB blocks, exportable, no-xattr), co-locating small ELF
        #    fragments losslessly so the repacked rootfs matches the exact stock 4KB alignment.
        print("[STEP 3] Repacking SquashFS 4.0 XZ (-b 131072 -e --no-xattr)...")
        elf_lib = [
            x
            for x in items
            if x[0].isfile()
            and x[0].size < 131072
            and x[0].name.lstrip("./").startswith("lib/")
            and x[1].startswith(b"\x7fELF")
        ]

        def write_and_pack(move_count: int) -> bytes:
            moved = {id(x) for x in elf_lib[:move_count]}
            ordered = []
            inserted = False
            for x in items:
                if id(x) in moved:
                    continue
                if not inserted and x[0].name.lstrip("./").startswith("dev/"):
                    ordered.extend(elf_lib[:move_count])
                    inserted = True
                ordered.append(x)
            with tarfile.open(mod_tar_path, "w", format=tarfile.USTAR_FORMAT) as tout:
                for m, d in ordered:
                    if m.isfile():
                        tout.addfile(m, io.BytesIO(d))
                    else:
                        tout.addfile(m)
            with open(mod_tar_path, "rb") as inp:
                r = subprocess.run(
                    [tar2sqfs, "-f", "-c", "xz", "-b", "131072", "-e", "--no-xattr", mod_sqfs_path],
                    stdin=inp,
                    capture_output=True,
                )
            if r.returncode != 0:
                raise RuntimeError(f"tar2sqfs failed: {r.stderr.decode('utf-8', 'ignore')}")
            return open(mod_sqfs_path, "rb").read()

        mod_sqfs_bytes = None
        fallback_bytes = None
        tried = set()
        candidates_k = [4, 3, 5, 6, 2, 7, 8, 1, 9, 10, len(elf_lib), 0]
        for k in candidates_k:
            k = max(0, min(k, len(elf_lib)))
            if k in tried:
                continue
            tried.add(k)
            cand = write_and_pack(k)
            fallback_bytes = cand
            sb_c = struct.unpack("<IIIIIHHHHHHQQQQQQQQ", cand[:96])
            print(f"  [pack k={k:2d}] sqfs=0x{len(cand):x} (target 0x{orig_sqfs_size:x}), bytes_used=0x{sb_c[12]:x}")
            if len(cand) == orig_sqfs_size:
                mod_sqfs_bytes = cand
                break

        if mod_sqfs_bytes is None:
            if not args.allow_size_change:
                raise RuntimeError(
                    "Could not match exact stock SquashFS alignment. Pass --allow-size-change to override."
                )
            mod_sqfs_bytes = fallback_bytes

        # 6. Optional sqfsdiff audit
        if sqfsdiff:
            print("[STEP 4] Running sqfsdiff audit against stock rootfs...")
            diff = subprocess.run(
                [sqfsdiff, "-a", orig_sqfs_path, "-b", mod_sqfs_path],
                capture_output=True,
                text=True,
            )
            for line in (diff.stdout + diff.stderr).strip().splitlines():
                print("   ", line)

        # 7. Assemble & independently verify final Realtek 0xa0000003 firmware
        print("[STEP 5] Assembling & verifying final firmware image...")
        payload = mod_sqfs_bytes + kern_bytes
        csum = rtk_compute_header_csum(payload)
        hdr = bytearray(orig_fw[:0x40])
        struct.pack_into(">I", hdr, 0x08, len(payload))
        struct.pack_into(">H", hdr, 0x10, csum)
        out_fw = bytes(hdr) + payload + orig_trailer

        ver_cs, ver_payload, ver_trailer = rtk_verify_image(out_fw)
        assert ver_cs == 0, f"Final checksum verification failed: 0x{ver_cs:04x}"
        assert ver_trailer == orig_trailer
        assert ver_payload[:4] == b"hsqs"
        assert ver_payload[len(mod_sqfs_bytes) : len(mod_sqfs_bytes) + 4] == b"\x5d\x00\x00\x80"

        out_dir = os.path.dirname(os.path.abspath(args.output))
        if out_dir:
            os.makedirs(out_dir, exist_ok=True)
        with open(args.output, "wb") as f:
            f.write(out_fw)

        sha = hashlib.sha256(out_fw).hexdigest()
        print(f"  Output:      {os.path.abspath(args.output)}")
        print(f"  Size:        {len(out_fw)} bytes (delta={len(out_fw) - len(orig_fw):+d}B)")
        print(f"  Kernel offs: 0x{0x40 + len(mod_sqfs_bytes):06x} (stock: 0x{0x40 + orig_sqfs_size:06x})")
        print(f"  Checksum:    0x{csum:04x} -> cfg_check_image2=0x{ver_cs:04x} (PASS)")
        print(f"  SHA256:      {sha}")
        print("\n=== PATCH & VERIFICATION PASSED! ===")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
