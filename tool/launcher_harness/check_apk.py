"""Checks release output against the launcher harness (addendum section 7.1).

Usage (Python 3, standard library only):

    python tool/launcher_harness/check_apk.py <app-release.apk> <harness-release.apk>

Prints, for each APK, where the harness marker string and the fictional harness
number are found, and whether the manifest names a call or SMS permission. The
**app** APK must show NOWHERE / NOWHERE / NONE. The harness APK is a control:
it must show the marker, which proves the search can find it.
"""

import sys
import zipfile

MARKER = b'THANAWIA_LAUNCHER_HARNESS_MARKER_7f3c91'
FICTIONAL_NUMBER = b'12025550100'
PERMISSIONS = [
    b'CALL_PHONE',
    b'SEND_SMS',
    b'CALL_PRIVILEGED',
    b'READ_PHONE_STATE',
    b'READ_CONTACTS',
]


def inspect(label: str, path: str) -> None:
    archive = zipfile.ZipFile(path)
    marker_in, number_in = [], []
    for info in archive.infolist():
        data = archive.read(info.filename)
        if MARKER in data:
            marker_in.append(info.filename)
        if FICTIONAL_NUMBER in data:
            number_in.append(info.filename)
    manifest = archive.read('AndroidManifest.xml')
    # Binary XML stores strings as UTF-16 (or UTF-8): look for both.
    permissions = [
        p.decode()
        for p in PERMISSIONS
        if p in manifest or p.decode().encode('utf-16-le') in manifest
    ]
    print(f'{label}: {len(archive.infolist())} entries')
    print('  marker found in:', marker_in or 'NOWHERE')
    print('  fictional harness number found in:', number_in or 'NOWHERE')
    print('  call/SMS permission strings in manifest:', permissions or 'NONE')


if __name__ == '__main__':
    inspect('app release', sys.argv[1])
    inspect('harness release (control)', sys.argv[2])
