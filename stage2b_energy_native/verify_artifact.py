"""Inspect the unsigned Stage 2-B binary on macOS or Windows."""

import argparse
import hashlib
import json
from pathlib import Path
import re
import struct
import uuid


def require(condition, message):
    if not condition:
        raise ValueError(message)


def inspect(binary, build_id, symbols, imports):
    require(len(binary) >= 32, "incomplete Mach-O header")
    magic, cpu, subtype, kind, commands, command_bytes, _, _ = struct.unpack_from("<8I", binary)
    require((magic, cpu, subtype & 0xFFFFFF, kind) == (0xFEEDFACF, 0x0100000C, 0, 6),
            "expected ARM64 Mach-O 64-bit MH_DYLIB")
    end = 32 + command_bytes
    require(end <= len(binary) and commands <= command_bytes // 8, "invalid load command bounds")

    builds, identities, dependencies, uuids, text_bases, initializers = [], [], [], [], [], []
    position = 32
    for _ in range(commands):
        require(position + 8 <= end, "missing load command header")
        command, size = struct.unpack_from("<2I", binary, position)
        require(size >= 8 and size % 8 == 0 and position + size <= end, "invalid load command size")
        command &= 0x7FFFFFFF
        require(command != 0x1D, "unexpected signature in unsigned deliverable")
        if command == 0x32:
            require(size >= 24, "short LC_BUILD_VERSION")
            builds.append(struct.unpack_from("<3I", binary, position + 8))
        if command == 0x1B:
            require(size == 24, "invalid LC_UUID")
            uuids.append(str(uuid.UUID(bytes=binary[position + 8:position + size])))
        if command in (0xC, 0xD, 0x18, 0x1F, 0x20, 0x23):
            require(size >= 24, "short dylib load command")
            name_offset, = struct.unpack_from("<I", binary, position + 8)
            require(24 <= name_offset < size, "invalid dylib name offset")
            name, terminator, _ = binary[position + name_offset:position + size].partition(b"\0")
            require(terminator, "unterminated dylib name")
            (identities if command == 0xD else dependencies).append(name.decode("ascii"))
        if command == 0x19:
            require(size >= 72, "short LC_SEGMENT_64")
            _, _, segment, base, _, file_offset, file_size, _, protection, count, _ = (
                struct.unpack_from("<2I16s4Q4I", binary, position)
            )
            require(size == 72 + 80 * count and file_offset + file_size <= len(binary),
                    "invalid segment range")
            if segment.rstrip(b"\0") == b"__TEXT" and protection & 4 and file_offset == 0:
                text_bases.append(base)
            for index in range(count):
                section = struct.unpack_from("<16s16sQQ8I", binary, position + 72 + 80 * index)
                name, owner, _, length, offset, _, _, _, flags, *_ = section
                if (flags & 0xFF) == 0x16:
                    require(length == 4 and file_offset <= offset <= file_offset + file_size - 4,
                            "invalid initializer offset section")
                    initializers.append((owner.rstrip(b"\0"), name.rstrip(b"\0"),
                                         struct.unpack_from("<I", binary, offset)[0]))
        position += size

    require(position == end and builds == [(2, 0x0F0600, 0x1B0200)], "wrong platform or versions")
    require(identities == ["@rpath/libstage2b_energy_single_write.dylib"], "unexpected install name")
    require(len(uuids) == 1, "missing or duplicate image UUID")
    uikit = "/System/Library/Frameworks/UIKit.framework/UIKit"
    system = "/usr/lib/libSystem.B.dylib"
    expected = {uikit, system, "/System/Library/Frameworks/Foundation.framework/Foundation",
                "/usr/lib/libobjc.A.dylib", "/System/Library/Frameworks/CoreFoundation.framework/CoreFoundation",
                "/System/Library/Frameworks/CoreGraphics.framework/CoreGraphics"}
    require({uikit, system} <= set(dependencies) <= expected, f"unexpected dependencies: {dependencies}")

    require(len(text_bases) == len(initializers) == 1, "expected one image initializer")
    owner, section_name, offset = initializers[0]
    constructor = re.search(r"(?m)^([0-9a-fA-F]+)\s+[tT]\s+_YYGStartNativeMenu\s*$", symbols)
    require(constructor and offset > 0 and text_bases[0] + offset == int(constructor[1], 16),
            "initializer does not point at the menu constructor")
    for symbol in ("_OBJC_CLASS_$_UIApplication", "_OBJC_CLASS_$_UIViewController", "__os_log_impl",
                   "_dlopen", "_dlsym", "_dlclose", "_pthread_main_np"):
        require(re.search(rf"(?m){re.escape(symbol)}\s*$", imports), f"missing import {symbol}")

    require(re.fullmatch(r"2B-W-[a-f0-9]{16}", build_id), "wrong build ID format")
    marker = f"YYG_2B_WRITE build={build_id}"
    for event in ("loaded", "created", "opened", "closed", "reattached", "position_saved", "energy_read",
                  "energy_increase_tapped", "energy_confirmation_shown", "energy_write_confirmed", "energy_write_stopped"):
        require(f"{marker} event={event}".encode("ascii") + b"\0" in binary, f"missing log event {event}")
    for item in (b"get_power", b"set_power", b"FindObjectsByType", b"GetInstanceID",
                 b"il2cpp_property_get_get_method", b"il2cpp_property_get_set_method",
                 b"il2cpp_method_get_declaring_type", b"il2cpp_runtime_invoke", b"il2cpp_thread_current"):
        require(item + b"\0" in binary, f"missing runtime lookup {item!r}")
    for item in (b"il2cpp_field_set_value", b"il2cpp_field_static_set_value", b"il2cpp_thread_attach"):
        require(item not in binary, f"unexpected field write or thread attachment name {item!r}")
    return {
        "format": "Mach-O 64-bit ARM64 MH_DYLIB",
        "platform": "iPhoneOS",
        "minimum_os": "15.6",
        "sdk": "27.2",
        "install_name": identities[0],
        "uuid": uuids[0],
        "libraries": dependencies,
        "constructor_symbol": "_YYGStartNativeMenu",
        "initializer_section": f"{owner.decode('ascii')},{section_name.decode('ascii')}",
        "build_marker": marker,
        "energy_accessors_present": ["get_power", "set_power"],
        "unsigned": True,
        "binary_bytes": len(binary),
        "binary_sha256": hashlib.sha256(binary).hexdigest(),
    }


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("binary", type=Path)
    parser.add_argument("build_id")
    parser.add_argument("--symbols", required=True, type=Path)
    parser.add_argument("--imports", required=True, type=Path)
    args = parser.parse_args()
    result = inspect(args.binary.read_bytes(), args.build_id, args.symbols.read_text(encoding="utf-8"),
                     args.imports.read_text(encoding="utf-8"))
    print(json.dumps(result, ensure_ascii=False, indent=2))
