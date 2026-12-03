"""One-off: replaces the @@NAME@@ placeholders in migration 37 with Arabic
place names written as hexadecimal UTF-8 (decoded inside the SQL), so the
migration file stays plain ASCII (finding 56). Run once; the migration is then
final. The names are the Arabic names of the existing reference places.
"""

import pathlib
import sys

NAMES = {
    "EGYPT_AR": "مصر",
    "CAIRO_AR": "القاهرة",
    "QALYUBIA_AR": "القليوبية",
    "SHOUBRA_AR": "شبرا",
    "SHOUBRA_KHEIMA_AR": "شبرا الخيمة",
    "AIN_SHAMS_AR": "عين شمس",
}

path = pathlib.Path(sys.argv[1])
text = path.read_text(encoding="utf-8")
for key, value in NAMES.items():
    expr = "convert_from(decode('" + value.encode("utf-8").hex() + "', 'hex'), 'UTF8')"
    text = text.replace("@@" + key + "@@", expr)
assert "@@" not in text, "an unfilled placeholder remains"
assert all(ord(c) < 128 for c in text), "the migration must be plain ASCII"
path.write_text(text, encoding="utf-8", newline="\n")
print("filled", path)
