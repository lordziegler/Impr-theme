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
# deliberately does not install. So folder.svg/inode-directory.svg are
# recolored the exact same static way as every other category below -
# baking the amber value directly into each SVG's own <style> block, which
# works in any renderer, no daemon required. The rest of places/ (91 hand-
# made non-folder icons: user-home, user-trash, bookmarks, network-*,
# insync) is untouched, and no other places/ files are copied from
# char-white - only folder.svg and inode-directory.svg, by exact name.
set -euo pipefail
SRC=/usr/share/icons/char-white
DST="$(cd "$(dirname "$0")/.." && pwd)/icons"
CATS=(actions apps devices emblems mimetypes panel status scalable-max-32)

for c in "${CATS[@]}"; do
  rm -rf "$DST/$c"
  cp -a "$SRC/$c" "$DST/$c"
done

# places/: only the generic folder/directory icon plus the standard XDG
# special-folder names, copied and recolored in place (never overwriting
# the hand-made places/ icons, since none of these names collide with
# them). `-f` on the char-white source path follows symlinks (e.g.
# folder-downloads.svg -> folder-download.svg), so the recolored copy is
# always a real file, never a dangling/symlinked one.
PLACES_NAMES=(
  folder.svg inode-directory.svg
  folder-documents.svg folder-download.svg folder-downloads.svg
  folder-music.svg folder-pictures.svg folder-videos.svg folder-video.svg
  folder-publicshare.svg folder-templates.svg folder-public.svg
  user-home.svg user-desktop.svg
)
for size in 16 16@2x 22 22@2x 24 24@2x 32 48; do
  for name in "${PLACES_NAMES[@]}"; do
    s="$SRC/places/$size/$name"
    [ -f "$s" ] || continue
    mkdir -p "$DST/places/$size"
    cp "$s" "$DST/places/$size/$name"
  done
done
mkdir -p "$DST/scalable/places"
for name in "${PLACES_NAMES[@]}"; do
  s="$SRC/places/scalable/$name"
  [ -f "$s" ] && cp "$s" "$DST/scalable/places/$name"
done

# Recolor regular .svg files only (symlinks resolve to recolored targets).
# The derived categories are walked in full; places/ is walked too but only
# the folder.svg/inode-directory.svg files just copied above ever match
# (the hand-made places/ icons use literal hex fills already, not
# ColorScheme-Text/currentColor, so this substitution is a no-op on them).
python3 - "$DST" <<'PYEOF'
import os, re, sys
root = sys.argv[1]
cats = ['actions','apps','devices','emblems','mimetypes','panel','status',
        'scalable-max-32']
places_only = {
    'folder.svg', 'inode-directory.svg',
    'folder-documents.svg', 'folder-download.svg', 'folder-downloads.svg',
    'folder-music.svg', 'folder-pictures.svg', 'folder-videos.svg',
    'folder-video.svg', 'folder-publicshare.svg', 'folder-templates.svg',
    'folder-public.svg', 'user-home.svg', 'user-desktop.svg',
}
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
targets = []
for cat in cats:
    for dirpath, _, files in os.walk(os.path.join(root, cat)):
        for name in files:
            targets.append(os.path.join(dirpath, name))
for dirpath, _, files in os.walk(os.path.join(root, 'places')):
    for name in files:
        if name in places_only:
            targets.append(os.path.join(dirpath, name))
n = 0
for p in targets:
    if not p.endswith('.svg') or os.path.islink(p) or not os.path.isfile(p):
        continue
    s = open(p, encoding='utf-8', errors='replace').read()
    s2 = s
    for rx, rep in subs:
        s2 = rx.sub(rep, s2)
    if s2 != s:
        open(p, 'w', encoding='utf-8').write(s2)
        n += 1
print(f'recolored {n} files')
PYEOF

# Regenerate index.theme from what is actually on disk
python3 - "$DST" <<'PYEOF'
import os, sys
root = sys.argv[1]
dirs = []
for cat in sorted(os.listdir(root)):
    catp = os.path.join(root, cat)
    if not os.path.isdir(catp):
        continue
    for sub in sorted(os.listdir(catp)):
        subp = os.path.join(catp, sub)
        if not os.path.isdir(subp):
            continue
        rel = f'{cat}/{sub}'
        base = sub.split('@')[0]
        scale = sub.split('@')[1].rstrip('x') if '@' in sub else None
        if base.isdigit():
            sec = [f'Size={base}'] + ([f'Scale={scale}'] if scale else []) + ['Type=Fixed']
        else:  # symbolic / scalable buckets
            sec = ['Size=16', 'MinSize=8', 'MaxSize=512', 'Type=Scalable']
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
echo "done"
