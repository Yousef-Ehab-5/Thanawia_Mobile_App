"""Extract outline icon paths (Material Icons, Simple Icons) into icons.json.

Run:  python extract_icons.py   (needs `pip install fonttools`)

Sources (not modified, read from the Flutter SDK and the pub cache):
  * Material Icons font + codepoints  (Apache-2.0)  -> Flutter SDK material_fonts
  * Simple Icons font (simple_icons 16.23.0, the package the app depends on, CC0)

Output: ../icons/icons.json  { name: { "vb": "x y w h", "d": "<path>" } }
Every icon is drawn as filled outline paths so SVG files stay self contained.
"""
import json
import os
import re
import sys

from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
from fontTools.ttLib import TTFont

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "icons", "icons.json")

FLUTTER = os.environ.get("FLUTTER_ROOT", r"C:\Developement\flutter")
MAT_DIR = os.path.join(FLUTTER, "bin", "cache", "artifacts", "material_fonts")
SIMPLE_DIR = os.path.join(
    os.environ["LOCALAPPDATA"], "Pub", "Cache", "hosted", "pub.dev", "simple_icons-16.23.0"
)

MATERIAL = """
search_outlined calendar_month_outlined school_outlined apartment_outlined person_outline
lock_outline shield_outlined storage_outlined cloud_outlined devices_outlined domain_outlined
dns_outlined hub_outlined key_outlined layers_outlined menu_book_outlined phone_android_outlined
payments_outlined policy_outlined schedule_outlined rule_outlined verified_user_outlined
groups_outlined event_available_outlined how_to_reg_outlined fact_check_outlined forum_outlined
event_seat_outlined location_on_outlined qr_code_2 bolt_outlined account_tree_outlined
table_chart_outlined notifications_none check_circle_outline cancel_outlined sync_alt
swap_horiz link code language vpn_key_outlined admin_panel_settings_outlined badge_outlined
manage_accounts_outlined edit_calendar_outlined task_alt help_outline info_outline
warning_amber_outlined rocket_launch_outlined flag_outlined route_outlined inventory_2_outlined
security gpp_good_outlined cloud_done_outlined smartphone phonelink_outlined account_balance_outlined
person_add_alt_outlined login_outlined logout_outlined mail_outline lock_reset
visibility_off_outlined filter_list_outlined tune_outlined event_note_outlined
assignment_turned_in_outlined confirmation_number_outlined history_outlined
perm_identity settings_outlined brush_outlined palette_outlined text_fields_outlined
format_size_outlined translate_outlined bug_report_outlined science_outlined
speed_outlined timer_outlined hourglass_empty_outlined block_outlined do_not_disturb_on_outlined
done_all check close arrow_forward arrow_downward arrow_upward expand_more
email_outlined link_outlined check_outlined arrow_forward_outlined insert_link_outlined home_outlined explore_outlined person_outlined lock_outlined computer_outlined
web_outlined desktop_windows_outlined admin_panel_settings public_outlined
group_outlined supervisor_account_outlined store_outlined business_outlined
folder_outlined description_outlined data_object data_array receipt_long_outlined
""".split()

SIMPLE = "flutter dart supabase postgresql git github android apple cloudflare".split()


def codepoints_material():
    mp = {}
    with open(os.path.join(MAT_DIR, "codepoints"), encoding="utf-8") as f:
        for line in f:
            parts = line.split()
            if len(parts) == 2:
                mp[parts[0]] = int(parts[1], 16)
    return mp


def codepoints_simple():
    src = open(os.path.join(SIMPLE_DIR, "lib", "src", "icon_data.g.dart"), encoding="utf-8").read()
    return {m.group(1): int(m.group(2), 16)
            for m in re.finditer(r"SimpleIcons (\w+) \[IconData\] with Unicode 0x([0-9a-f]+)", src)}


def glyph(font, cp):
    cmap = font.getBestCmap()
    name = cmap.get(cp)
    if name is None:
        return None
    gs = font.getGlyphSet()
    upm = font["head"].unitsPerEm
    pen = SVGPathPen(gs, ntos=lambda v: ("%.1f" % v).rstrip("0").rstrip("."))
    # Flip Y (font space is y-up); the font's ascender/descender frame the em box.
    asc = font["hhea"].ascent
    tp = TransformPen(pen, (1, 0, 0, -1, 0, asc))
    gs[name].draw(tp)
    d = pen.getCommands()
    if not d:
        return None
    width = gs[name].width or upm
    return {"vb": "0 0 %d %d" % (width, upm), "d": d}


def main():
    out = {}
    missing = []
    mat_font = TTFont(os.path.join(MAT_DIR, "materialicons-regular.otf"))
    mp = codepoints_material()
    for n in MATERIAL:
        cp = mp.get(n)
        g = glyph(mat_font, cp) if cp else None
        if g:
            out["m_" + n] = g
        else:
            missing.append(n)
    s_font = TTFont(os.path.join(SIMPLE_DIR, "fonts", "SimpleIcons.ttf"))
    sp = codepoints_simple()
    for n in SIMPLE:
        cp = sp.get(n)
        g = glyph(s_font, cp) if cp else None
        if g:
            out["s_" + n] = g
        else:
            missing.append("simple:" + n)
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, "w", encoding="utf-8") as f:
        json.dump(out, f, indent=0)
    print("icons written:", len(out))
    if missing:
        print("missing:", ", ".join(missing))


if __name__ == "__main__":
    sys.exit(main())
