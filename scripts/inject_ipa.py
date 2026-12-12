#!/usr/bin/env python3
"""
Injects CursedTroll.dylib into a decrypted iOS IPA for TrollStore or Sideload.
Works directly on Windows (requires `pip install lief`).

Usage:
    python scripts/inject_ipa.py --input-dir "path/to/decrypted_ipa_folder" --dylib "CursedTroll.dylib" --output "CursedTroll_v1.8.1.ipa"
"""

import argparse
import os
import shutil
import tempfile
import zipfile
import plistlib

try:
    import lief
except ImportError as exc:
    raise SystemExit("Install LIEF first: pip install lief") from exc


def find_app_dir(root_dir: str) -> str:
    payload = os.path.join(root_dir, "Payload")
    search_root = payload if os.path.isdir(payload) else root_dir
    for entry in os.listdir(search_root):
        if entry.endswith(".app") and os.path.isdir(os.path.join(search_root, entry)):
            return os.path.join(search_root, entry)
    raise FileNotFoundError(f"No .app bundle found under {search_root}")


def inject_dylib(app_dir: str, dylib_path: str) -> None:
    plist_path = os.path.join(app_dir, "Info.plist")
    with open(plist_path, "rb") as fp:
        plist = plistlib.load(fp)

    exe_name = plist["CFBundleExecutable"]
    exe_path = os.path.join(app_dir, exe_name)
    if not os.path.isfile(exe_path):
        raise FileNotFoundError(f"Executable not found: {exe_path}")

    frameworks_dir = os.path.join(app_dir, "Frameworks")
    os.makedirs(frameworks_dir, exist_ok=True)
    dylib_name = os.path.basename(dylib_path)
    dst_dylib = os.path.join(frameworks_dir, dylib_name)
    shutil.copy2(dylib_path, dst_dylib)

    load_cmd_path = f"@rpath/{dylib_name}"
    fat = lief.MachO.parse(exe_path)
    if fat is None:
        raise RuntimeError(f"Failed to parse Mach-O binary: {exe_path}")

    for binary in fat:
        already = any(lib.name == load_cmd_path for lib in binary.libraries)
        if not already:
            binary.add_library(load_cmd_path)

        # Ensure @executable_path/Frameworks rpath exists
        has_rpath = False
        for cmd in binary.commands:
            if cmd.command == lief.MachO.LoadCommand.TYPE.RPATH:
                if getattr(cmd, "path", "") == "@executable_path/Frameworks":
                    has_rpath = True
        if not has_rpath:
            binary.add(lief.MachO.RPathCommand("@executable_path/Frameworks"))

    fat.write(exe_path)
    print(f"[+] Injected {load_cmd_path} into {exe_name}")


def pack_ipa(payload_parent: str, output_ipa: str) -> None:
    payload_dir = os.path.join(payload_parent, "Payload")
    with zipfile.ZipFile(output_ipa, "w", compression=zipfile.ZIP_DEFLATED) as zf:
        for root, _, files in os.walk(payload_dir):
            for fname in files:
                full = os.path.join(root, fname)
                rel = os.path.relpath(full, payload_parent)
                zf.write(full, rel)
    print(f"[+] Created IPA: {output_ipa}")


def main() -> None:
    parser = argparse.ArgumentParser(description="Inject CursedTroll.dylib into an iOS IPA")
    parser.add_argument("--input-dir", required=True, help="Directory containing Payload/<App>.app")
    parser.add_argument("--dylib", required=True, help="Path to compiled CursedTroll.dylib")
    parser.add_argument("--output", required=True, help="Output .ipa file path")
    args = parser.parse_args()

    if not os.path.isfile(args.dylib):
        raise SystemExit(f"Dylib not found: {args.dylib}")

    with tempfile.TemporaryDirectory() as tmp:
        src_payload = os.path.join(args.input_dir, "Payload")
        if not os.path.isdir(src_payload):
            raise SystemExit(f"Payload folder not found in {args.input_dir}")
        work_payload = os.path.join(tmp, "Payload")
        shutil.copytree(src_payload, work_payload)
        app_dir = find_app_dir(tmp)
        inject_dylib(app_dir, args.dylib)
        pack_ipa(tmp, args.output)


if __name__ == "__main__":
    main()
