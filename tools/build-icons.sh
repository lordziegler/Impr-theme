#!/usr/bin/env bash
# Rebuild the Imperator icon theme's char-white-derived categories.
# Idempotent: deletes and re-copies the derived categories. Hand-made
# places/* files are never touched: the copy loop skips any name that
# already exists (in any form), and the recolor pass only visits places
# files this script itself created (tracked via a manifest) — walking all
# of places/ would rewrite the hand-made amber folders.
set -euo pipefail
SRC=/usr/share/icons/char-white
DST="$(cd "$(dirname "$0")/.." && pwd)/icons"
CATS=(actions apps devices emblems mimetypes panel status scalable-max-32)
MANIFEST=$(mktemp)
trap 'rm -f "$MANIFEST"' EXIT

for c in "${CATS[@]}"; do
  rm -rf "$DST/$c"
  cp -a "$SRC/$c" "$DST/$c"
done
# places: additive only — never overwrite the hand-made amber folders.
# cp -an alone is not enough: char-white aliases size dirs as symlinks
# (16@2x -> 16), and when the destination name already exists as a real
# hand-made directory, cp -an copies INTO it (nesting a dangling symlink)
# instead of skipping. Test the DESTINATION: if the name is already owned
# in any form, skip. (Testing the source's type doesn't work — test -d
# dereferences symlinks, so a symlink-to-dir alias passes -d.)
while IFS= read -r -d '' f; do
  rel=${f#"$SRC/places/"}
  dst="$DST/places/$rel"
  if [ -e "$dst" ] || [ -L "$dst" ]; then
    continue   # name already owned by hand-made content; never touch it
  fi
  mkdir -p "$DST/places/$(dirname "$rel")"
  cp -a "$f" "$dst"
  printf '%s\0' "$dst" >> "$MANIFEST"
done < <(find "$SRC/places" \( -type f -o -type l \) -print0)

# Recolor regular .svg files only (symlinks resolve to recolored targets).
# Derived categories are walked in full; places is restricted to the files
# the copy loop just created — hand-made bytes must survive untouched.
python3 - "$DST" "$MANIFEST" <<'PYEOF'
import os, re, sys
root, manifest = sys.argv[1], sys.argv[2]
cats = ['actions','apps','devices','emblems','mimetypes','panel','status',
        'scalable-max-32']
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
with open(manifest, 'rb') as mf:
    targets += [p.decode() for p in mf.read().split(b'\0') if p]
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
    f.write('Comment=char-white line icons in CRT amber - House Corrino aesthetic\n')
    f.write('Inherits=char-white,breeze-dark,hicolor\n')
    f.write('Directories=' + ','.join(d for d, _ in dirs) + '\n\n')
    for d, sec in dirs:
        f.write(f'[{d}]\n' + '\n'.join(sec) + '\n\n')
print(f'index.theme: {len(dirs)} directories')
PYEOF
echo "done"
