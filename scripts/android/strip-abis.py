#!/usr/bin/env python3
"""Copy an APK while dropping native libraries for ABIs the build does not ship.

The release/debug APKs produced by `assembleDebug`/`assembleRelease` always carry
all four ABIs configured in `android/shared-core.properties`. A local acceptance
APK for a phone only needs the phone's ABI, and dropping the rest cuts the
download from ~78 MB to ~33 MB for an arm64-only debug build.

Entries are copied with their original compression method and external
attributes so the archive keeps working exactly like the Gradle output; only
`lib/<abi>/` entries for ABIs outside `keep` are removed. The stripped APK is
left unsigned (its original signature no longer matches the rewritten archive),
so the caller must align and re-sign it.
"""

from __future__ import annotations

import sys
import zipfile

USAGE = "usage: strip-abis.py <input.apk> <output.apk> <abi[,abi...]>"


def strip_abis(source: str, destination: str, keep: set[str]) -> int:
    """Write `source` to `destination` without `lib/` entries for dropped ABIs.

    Returns the number of dropped entries.
    """
    dropped = 0
    with zipfile.ZipFile(source) as zin:
        with zipfile.ZipFile(
            destination, "w", zipfile.ZIP_DEFLATED, allowZip64=True
        ) as zout:
            for info in zin.infolist():
                name = info.filename
                if name.startswith("lib/"):
                    parts = name.split("/")
                    if len(parts) > 1 and parts[1] not in keep:
                        dropped += 1
                        continue
                entry = zipfile.ZipInfo(name, date_time=info.date_time)
                entry.compress_type = info.compress_type
                entry.external_attr = info.external_attr
                entry.create_system = info.create_system
                zout.writestr(entry, zin.read(name))
    return dropped


def main(argv: list[str]) -> int:
    if len(argv) != 4:
        print(USAGE, file=sys.stderr)
        return 2
    source, destination, abis = argv[1], argv[2], argv[3]
    keep = {abi.strip() for abi in abis.split(",") if abi.strip()}
    if not keep:
        print(f"no ABI to keep: {abis!r}", file=sys.stderr)
        return 2
    dropped = strip_abis(source, destination, keep)
    print(f"kept abis={sorted(keep)} dropped={dropped} entries -> {destination}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
