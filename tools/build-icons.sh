#!/usr/bin/env bash
# Rebuild the Imperator icon theme's char-white-derived categories.
# Idempotent: deletes and re-copies the derived categories, then recolors
# them to the amber palette.
#
# places/ is NOT left alone (former design, proven wrong): the folder.svg
# and inode-directory.svg generic icons under places/ used to be left as
# raw char-white originals, on the assumption that Inherits=char-white plus
# a running KDE color-scheme daemon would tint their embedded
# ColorScheme-Text/currentColor stylesheet to amber live. Verified on a
# real Niri + Dolphin/Filelight session with kdeglobals correctly set to
# ImperatorDark: this dynamic tinting does not happen without
# plasma-integration providing the KIconEngine, which this minimal setup
# deliberately does not install. So every semantic folder/user-* icon is
# recolored the exact same static way as every other category below -
# baking the amber value directly into each SVG's own <style> block, which
# works in any renderer, no daemon required.
#
# The places/ set is derived dynamically from char-white's full folder-*/
# user-*  name list rather than a hand-picked handful: KDE assigns
# heuristic icon names per folder (e.g. folder-script for ~/Projects, via
# ~/.local/share/user-places.xbel bookmark:icon overrides), and any name
# missing from Imperator silently falls back through Inherits= to char-
# white's unrecolored original, which is exactly the "some folders are
# amber, some are grey-blue" inconsistency this theme exists to avoid.
# Literal color-tag folders (folder-red, folder-blue, ...) are excluded on
# purpose: those are Dolphin's manual per-folder color-tagging feature and
# must keep their real color, not turn into indistinguishable amber.
# The rest (places/ hand-made icons: user-trash, bookmarks, network-*,
# insync) is untouched - none of their names collide with the derived set.
set -euo pipefail
SRC=/usr/share/icons/char-white
DST="$(cd "$(dirname "$0")/.." && pwd)/icons"
CATS=(actions apps devices emblems mimetypes panel status scalable-max-32)

for c in "${CATS[@]}"; do
  rm -rf "$DST/$c"
  cp -a "$SRC/$c" "$DST/$c"
done

# places/ + scalable/places/: derive the semantic folder-*/user-* name set
# from char-white itself, copy every size (dereferencing symlinks so the
# copy is always a real, independently recolorable file), then recolor.
python3 - "$SRC" "$DST" <<'PYEOF'
import os, re, sys

src, dst = sys.argv[1], sys.argv[2]

COLOR_TAG_EXCLUDE = {
    'folder-red', 'folder-orange', 'folder-yellow', 'folder-green',
    'folder-teal', 'folder-cyan', 'folder-blue', 'folder-bluegrey',
    'folder-indigo', 'folder-violet', 'folder-magenta', 'folder-pink',
    'folder-brown', 'folder-grey', 'folder-gray', 'folder-black',
    'folder-white', 'folder-vermillion', 'folder-aubergine',
    'folder-bordeaux',
}

names = set()
for fn in os.listdir(os.path.join(src, 'places', '16')):
    if not fn.endswith('.svg'):
        continue
    stem = fn[:-4]
    if not (stem.startswith('folder-') or stem.startswith('folder_')
            or stem.startswith('user-')
            or stem in ('folder', 'inode-directory')):
        continue
    if stem in COLOR_TAG_EXCLUDE:
        continue
    names.add(fn)

sizes = ['16', '16@2x', '22', '22@2x', '24', '24@2x', '32', '48', '64', '96']
for size in sizes:
    sdir = os.path.join(src, 'places', size)
    if not os.path.isdir(sdir):
        continue
    ddir = os.path.join(dst, 'places', size)
    os.makedirs(ddir, exist_ok=True)
    for name in names:
        sp = os.path.join(sdir, name)
        if os.path.isfile(sp):
            data = open(sp, 'rb').read()
            open(os.path.join(ddir, name), 'wb').write(data)

sdir = os.path.join(src, 'places', 'scalable')
ddir = os.path.join(dst, 'scalable', 'places')
os.makedirs(ddir, exist_ok=True)
for name in names:
    sp = os.path.join(sdir, name)
    if os.path.isfile(sp):
        data = open(sp, 'rb').read()
        open(os.path.join(ddir, name), 'wb').write(data)

print(f'places: derived {len(names)} semantic folder/user names')

# Recolor regular .svg files only (symlinks already resolved to real files
# above). The derived categories are walked in full; places/ and
# scalable/places/ are walked too but only the names just copied above
# ever match (the hand-made places/ icons use literal hex fills already,
# not ColorScheme-Text/currentColor, so this substitution is a no-op).
cats = ['actions', 'apps', 'devices', 'emblems', 'mimetypes', 'panel',
        'status', 'scalable-max-32']
subs = [
    (re.compile(r'(\.ColorScheme-Text\s*\{\s*color:\s*)[^;}]+', re.I), r'\g<1>#d4a843'),
    (re.compile(r'(\.ColorScheme-Highlight\s*\{\s*color:\s*)[^;}]+', re.I), r'\g<1>#ffd700'),
    (re.compile(r'#bbccdd', re.I), '#d4a843'),
    (re.compile(r'#ffffff', re.I), '#d4a843'),
    (re.compile(r'(fill|stroke|stop-color)(="|:)\s*#fff\b', re.I), r'\g<1>\g<2>#d4a843'),
    (re.compile(r'(fill|stroke)(="|:)\s*white\b', re.I), r'\g<1>\g<2>#d4a843'),
    (re.compile(r'#1ad6ab', re.I), '#c8960c'),
    (re.compile(r'#ffcb01', re.I), '#c8960c'),
    (re.compile(r'#329db6', re.I), '#5b8da8'),
    (re.compile(r'#5294e2', re.I), '#5b8da8'),
]
# char-white bundles decorative named gradients (cyberblue, lemon, redcarbon,
# arrongin, aurora...) as the VISIBLE fill/stroke on ~142 icons across
# status/devices/emblems/panel/etc - none of them caught by the literal-hex
# subs above since the gradient stop colors vary per icon. Found live
# 2026-07-09 via a still-blue Bluetooth tray icon in fuzzel despite the rest
# of the icon already having a correctly-amber ColorScheme-Text block sitting
# unused right next to it. Flattened to solid amber unconditionally (user
# call: consistency over keeping battery/dialog/vcs/package status colors
# semantic) - EXCEPT actions/, whose only gradient users are the legitimate
# per-file color-tag pickers (flag-red/blue/green/yellow,
# colors-chromared/blue/green), which must stay their real color to be
# usable as a color picker at all.
GRADIENT_FILL_RX = re.compile(r'''(fill|stroke)=(["'])url\(#[^)]*\)\2''')
# fill/stroke="currentColor" paired with class="ColorScheme-Text"/"-Highlight"
# is the standard KDE icon recoloring trick: a live KIconEngine substitutes
# the <style> block's color at render time. This setup has no such daemon by
# design (see header), so the color is baked as a static value in the
# <style> block instead - which works for KDE Frameworks 6 apps (Dolphin)
# because plasma-integration's KColorSchemeManager reads kdeglobals and
# reinjects the color anyway, but does NOT work for fuzzel: verified live
# 2026-07-09 that fuzzel's libresvg usage does not resolve currentColor via
# the <style> block at all (a plain fill="#ff0000" test icon rendered
# correctly; every real currentColor-based icon did not, across four
# separate live re-tests). Flatten currentColor to a literal fill value per
# tag, keyed by whichever ColorScheme class is present on that same tag, so
# no renderer needs to resolve the indirection at all.
TAG_RX = re.compile(r'<[a-zA-Z][\w:-]*\b[^>]*>')
def _flatten_currentcolor(tag):
    if 'currentColor' not in tag:
        return tag
    if 'ColorScheme-Highlight' in tag:
        return tag.replace('currentColor', '#ffd700')
    if 'ColorScheme-Text' in tag:
        return tag.replace('currentColor', '#d4a843')
    return tag
targets = []
for cat in cats:
    for dirpath, _, files in os.walk(os.path.join(dst, cat)):
        for name in files:
            targets.append((os.path.join(dirpath, name), cat))
for placesdir in (os.path.join(dst, 'places'), os.path.join(dst, 'scalable', 'places')):
    for dirpath, _, files in os.walk(placesdir):
        for name in files:
            if name in names:
                targets.append((os.path.join(dirpath, name), 'places'))

n = 0
for p, cat in targets:
    if not p.endswith('.svg') or os.path.islink(p) or not os.path.isfile(p):
        continue
    s = open(p, encoding='utf-8', errors='replace').read()
    s2 = s
    for rx, rep in subs:
        s2 = rx.sub(rep, s2)
    if cat != 'actions':
        s2 = GRADIENT_FILL_RX.sub(r'\g<1>=\g<2>#d4a843\g<2>', s2)
    s2 = TAG_RX.sub(lambda m: _flatten_currentcolor(m.group(0)), s2)
    if s2 != s:
        open(p, 'w', encoding='utf-8').write(s2)
        n += 1
print(f'recolored {n} files')
PYEOF

# Regenerate index.theme from what is actually on disk
python3 - "$DST" <<'PYEOF'
import os, sys
root = sys.argv[1]
# Freedesktop Context= per top-level category, matching char-white's own
# index.theme convention. Not cosmetic: fuzzel's dir_context_is_allowed()
# (icon.c) hard-rejects any icon directory whose Context isn't exactly
# "applications", "apps", or "legacy" (case-insensitive) - including a
# MISSING Context key, which it treats as reject, not accept. Every
# directory this script ever generated was missing Context= entirely, so
# fuzzel discarded 100% of Imperator's directories for every icon lookup
# and silently fell through Inherits= to char-white (or further, to
# /usr/share/pixmaps) for every single icon. Found live 2026-07-09 by
# reading fuzzel's source after four other theories (icon-theme.cache,
# currentColor, SVG structure) each failed to explain a plain solid-fill
# test icon still not showing up at all.
CONTEXT = {
    'actions': 'Actions', 'apps': 'Applications', 'devices': 'Devices',
    'emblems': 'Emblems', 'mimetypes': 'MimeTypes', 'panel': 'Applications',
    'places': 'Places', 'status': 'Status', 'scalable-max-32': 'Status',
}
dirs = []
for cat in sorted(os.listdir(root)):
    catp = os.path.join(root, cat)
    if not os.path.isdir(catp):
        continue
    context = CONTEXT.get(cat, 'Applications')
    for sub in sorted(os.listdir(catp)):
        subp = os.path.join(catp, sub)
        if not os.path.isdir(subp):
            continue
        rel = f'{cat}/{sub}'
        base = sub.split('@')[0]
        scale = sub.split('@')[1].rstrip('x') if '@' in sub else None
        if base.isdigit():
            sec = [f'Size={base}'] + ([f'Scale={scale}'] if scale else []) + ['Type=Fixed', f'Context={context}']
        else:  # symbolic / scalable buckets
            sec = ['Size=16', 'MinSize=8', 'MaxSize=512', 'Type=Scalable', f'Context={context}']
        dirs.append((rel, sec))
    # categories whose icons sit directly in the category dir (e.g. scalable-max-32/status)
with open(os.path.join(root, 'index.theme'), 'w') as f:
    f.write('[Icon Theme]\nName=Imperator\n')
    f.write('Comment=char-white line icons recolored CRT amber; folders inherited from char-white - House Corrino aesthetic\n')
    f.write('Inherits=char-white,breeze-dark,hicolor\n')
    f.write('Directories=' + ','.join(d for d, _ in dirs) + '\n\n')
    for d, sec in dirs:
        f.write(f'[{d}]\n' + '\n'.join(sec) + '\n\n')
print(f'index.theme: {len(dirs)} directories')
PYEOF

# fuzzel does not fall back to a live directory scan when icon-theme.cache
# is missing (unlike GTK's own IconTheme) - without a fresh cache it treats
# the whole theme as unusable and falls through Inherits= to char-white's
# unrecolored originals for every icon. Regenerate on every build.
command -v gtk-update-icon-cache >/dev/null 2>&1 && gtk-update-icon-cache -f -t "$DST" >/dev/null 2>&1
echo "done"
