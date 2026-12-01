"""Check the unsigned iPhoneOS Framework and its byte-identical standalone binary."""
import hashlib
import json
from pathlib import Path
import plistlib
import re
import struct
import sys

FRAMEWORK = "Stage0NCtor"
VERSION = (15 << 16) | (6 << 8)
SDK = (27 << 16) | (2 << 8)
BUILD_ID = Path(__file__).resolve().parent / "src" / "build_id.h"


def require(condition, message):
    if not condition:
        raise ValueError(message)


def inspect_macho(binary, symbols, imports):
    magic, cpu, subtype, kind, count, cmd_size, _, _ = struct.unpack_from("<8I", binary)
    require((magic, cpu, subtype & 0xFFFFFF, kind) == (0xFEEDFACF, 0x0100000C, 0, 6),
            "expected 64-bit arm64 MH_DYLIB")
    end = 32 + cmd_size
    require(end <= len(binary) and count <= cmd_size // 8, "invalid load command bounds")
    pos = 32
    builds, identities, dependencies, initializers = [], [], [], []
    for _ in range(count):
        command, size = struct.unpack_from("<II", binary, pos)
        require(size >= 8 and size % 8 == 0 and pos + size <= end, "invalid load command size")
        command &= 0x7FFFFFFF
        require(command != 0x1D, "unexpected signature")
        if command == 0x32:
            require(size >= 24, "short LC_BUILD_VERSION")
            builds.append(struct.unpack_from("<3I", binary, pos + 8))
        if command in {0x0C, 0x0D, 0x18, 0x1F, 0x20, 0x23}:
            require(size >= 24, "short dylib load command")
            name_offset, = struct.unpack_from("<I", binary, pos + 8)
            require(24 <= name_offset < size, "invalid install name offset")
            raw_name = binary[pos + name_offset:pos + size]
            name, terminator, _ = raw_name.partition(b"\0")
            require(terminator, "unterminated dylib name")
            (identities if command == 0x0D else dependencies).append(name.decode("ascii"))
        if command == 0x19:
            require(size >= 72, "short LC_SEGMENT_64")
            segment = struct.unpack_from("<II16s4Q4I", binary, pos)
            require(size == 72 + 80 * segment[9], "invalid segment section count")
            for i in range(segment[9]):
                section = struct.unpack_from("<16s16sQQ8I", binary, pos + 72 + 80 * i)
                name, sec_segment, _, length, offset, _, _, _, flags, *_ = section
                name, sec_segment = name.rstrip(b"\0"), sec_segment.rstrip(b"\0")
                if flags & 0xFF in (0x09, 0x16):
                    initializers.append((name, sec_segment, length, offset, flags & 0xFF, segment[3]))
        pos += size

    require(pos == end and builds == [(2, VERSION, SDK)], "wrong iPhoneOS platform or version")
    install_name = f"@rpath/{FRAMEWORK}.framework/{FRAMEWORK}"
    require(identities == [install_name], "unexpected Framework install name")
    require(dependencies == ["/usr/lib/libSystem.B.dylib"], "unexpected dynamic dependencies")
    require(re.search(r"\b_+os_log_impl\b", imports), "logging implementation is missing")
    require(len(initializers) == 1, "expected one initializer section")
    name, segment, length, offset, section_type, base = initializers[0]
    item_size = 4 if section_type == 0x16 else 8
    require(length == item_size and 0 < offset <= len(binary) - length,
            "expected exactly one initializer entry")
    entry = int.from_bytes(binary[offset:offset + length], "little")
    constructor = re.search(r"(?m)^([0-9a-fA-F]+)\s+[tT]\s+_stage0n_constructor\s*$", symbols)
    require(entry != 0 and constructor, "constructor missing")
    if section_type == 0x16:
        require(base + entry == int(constructor[1], 16), "initializer offset points elsewhere")
    marker = re.search(rb'"(YYG_0N_CTOR build=[0-9A-Za-z-]+)"', BUILD_ID.read_bytes())
    require(marker and marker[1] + b"\0" in binary, "frozen build marker missing")
    return {
        "format": "Mach-O 64-bit ARM64 MH_DYLIB",
        "platform": "iPhoneOS",
        "minimum_os": "15.6",
        "sdk": "27.2",
        "install_name": install_name,
        "libraries": dependencies,
        "initializer_section": f"{segment.decode()},{name.decode()}",
        "constructor_symbol": "_stage0n_constructor",
        "initializer_offset_matches_symbol": True if section_type == 0x16 else None,
        "marker": marker[1].decode("ascii"),
        "signed": False,
        "device_test_performed": False,
    }


def inspect_framework(root, symbols, imports):
    bundle = root / f"{FRAMEWORK}.framework"
    data = (bundle / FRAMEWORK).read_bytes()
    require((root / "libstage0n_ctor_oslog.dylib").read_bytes() == data,
            "standalone library differs from the Framework executable")
    plist = plistlib.loads((bundle / "Info.plist").read_bytes())
    for key, value in {
        "CFBundleExecutable": FRAMEWORK,
        "CFBundlePackageType": "FMWK",
        "CFBundleIdentifier": "com.stage0n.ctorprobe",
        "CFBundleSupportedPlatforms": ["iPhoneOS"],
        "MinimumOSVersion": "15.6",
    }.items():
        require(plist.get(key) == value, f"unexpected {key}")
    verified = inspect_macho(data, symbols, imports)
    verified["binary_sha256"] = hashlib.sha256(data).hexdigest()
    verified["binary_bytes"] = len(data)
    return verified


if __name__ == "__main__":
    payload, symbol_file, import_file = map(Path, sys.argv[1:])
    print(json.dumps(inspect_framework(payload, symbol_file.read_text(), import_file.read_text()), indent=2))
