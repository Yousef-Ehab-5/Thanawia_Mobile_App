"""Scans a built release artifact for fictional demo content (Phase 8).

    python tool/release_scan/scan_demo_content.py path/to/app-release.apk
    python tool/release_scan/scan_demo_content.py path/to/web/build/dir

A release or production build must not contain the fictional demo catalog, the
demo repositories' strings or the prototype screens' strings. The scan looks for
those strings (as UTF-8 and UTF-16LE, the two encodings a Dart snapshot or a
compiled JavaScript bundle uses) in every file of an APK / zip or a directory,
and exits 1 when any is found. It reads files only; it never writes anything.

MUST_BE_ABSENT strings come from the fictional data and the prototype screens.
(The generic word "Demo" is not listed: the apps legitimately label a record
that the *database* marks as fictional; that label is data-driven.)
"""

import os
import re
import sys
import zipfile

MUST_BE_ABSENT = [
    # The fictional demo catalog (lib/data/demo, supabase/seed).
    "Horizon Learning Center",
    "Nile Academy",
    "Delta Study Hub",
    "demo-center-horizon",
    "demo-center-nile",
    "demo-center-delta",
    "demo-branch-",
    "Demo address",
    # Demo repositories and the prototype's simulation.
    "DemoListingsRepository",
    "DemoBookingWorld",
    "DemoAuthRepository",
    "DemoBooksRepository",
    "DemoStaffRepository",
    "demo.student@example.test",
    "00000000-0000-4000-8000-00000000d001",
    # Prototype screens and captions.
    "Prototype tools",
    "Center staff console",
    "Demo account",
    "Demo Student",
    "Study books",
    "Browse study books by subject",
    # Dashboard switches that create fictional records (development only).
    "Fictional demo center",
    "Fictional demo teacher",
]

# A Supabase SECRET key (never allowed in an app or a browser bundle; only the
# publishable key, "sb_publishable_...", may be there). The bare prefix
# "sb_secret_" is allowed: the Supabase SDK contains it to recognise and refuse
# such a key.
SECRET_KEY_PATTERN = re.compile(rb"sb_secret_[A-Za-z0-9_-]{16,}")


# Dormant strings that are allowed to remain: the caption the generated
# localization carries for a record that the DATABASE marks fictional. A
# production project holds no such record (migration 36), so it is never shown.
ALLOWED_DORMANT = ["Demo content"]


def variants(text):
    return {
        "utf-8": text.encode("utf-8"),
        "utf-16": text.encode("utf-16-le"),
    }


def scan_bytes(label, data, hits):
    if SECRET_KEY_PATTERN.search(data):
        hits.append((label, "a Supabase secret key (sb_secret_...)", "utf-8"))
    for needle in MUST_BE_ABSENT:
        for encoding, raw in variants(needle).items():
            if raw in data:
                hits.append((label, needle, encoding))


def scan_zip(path, hits):
    with zipfile.ZipFile(path) as archive:
        for info in archive.infolist():
            if info.is_dir():
                continue
            scan_bytes(info.filename, archive.read(info), hits)


def scan_directory(path, hits):
    for root, _, files in os.walk(path):
        for name in files:
            full = os.path.join(root, name)
            with open(full, "rb") as handle:
                scan_bytes(os.path.relpath(full, path), handle.read(), hits)


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    target = sys.argv[1]
    hits = []
    if os.path.isdir(target):
        scan_directory(target, hits)
    else:
        scan_zip(target, hits)
    if hits:
        print(f"FOUND {len(hits)} demo marker(s) in {target}:")
        for label, needle, encoding in hits:
            print(f"  {label}: {needle!r} ({encoding})")
        sys.exit(1)
    print(f"clean: none of {len(MUST_BE_ABSENT)} demo markers found in {target}")
    print(f"  (allowed dormant strings, not scanned: {ALLOWED_DORMANT})")


if __name__ == "__main__":
    main()
