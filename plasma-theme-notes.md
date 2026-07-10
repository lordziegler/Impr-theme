# Imperator on KDE Plasma — design notes, deploy & test

Companion to `kde-minimal-deps.md`. That file documents the minimal KDE
daemon set for the Niri session; this one documents the full-Plasma theme
artifacts under `plasma/` and the char-white icon fork.

## Visual principles (from the design handoff)

- CRT amber on organic black. Base surfaces `#0E0C08 -> #141008 -> #1A1408`
  by elevation; hover `#241C0C`; active/selection `#1E1808`.
- **Zero rounded corners.** Every rectangle is sharp. Circles are allowed
  only where the control is genuinely circular (radio indicators, slider
  handles) and in blurred shadows.
- **`#FFD700` is a signal, not a paint.** It appears only as selection
  foreground, keyboard focus, the active-task underline and checked
  markers. Never as a background or passive chrome.
- Flat: no gradients in widgets. The only soft element is the pure-black
  window shadow.
- 1px borders everywhere, `#2A2010` at rest, `#C8960C` for the active
  window frame and tooltips.

## How color propagates (the one thing to understand)

`plasma/colors/ImperatorDark.colors` is the single color definition for
the Plasma session. The desktoptheme SVGs and char-white-style icons use
`class="ColorScheme-*"` + `fill="currentColor"`, so Plasma re-paints them
from the active scheme at runtime. That is why:

- `plasma/desktoptheme/imperator/` contains **geometry-only** edits
  (squared corners); recoloring those SVGs by hand would be wrong.
- The theme ships only the edited files; Plasma falls back to Breeze
  (`default`) for everything else.
- Changing the palette later = edit the `.colors` file (plus the GTK/Qt
  files listed under Customization in README.md). Do not touch SVGs.

Aurorae is the exception: it cannot read the color scheme, so
`plasma/aurorae/Imperator/*.svg` carry literal palette values.

## Deploy (symlinks, repo = source of truth)

    mkdir -p ~/.local/share/color-schemes ~/.local/share/aurorae/themes ~/.local/share/plasma/desktoptheme
    ln -s ~/Projects/Imperator-dotfiles/Impr-theme/plasma/colors/ImperatorDark.colors ~/.local/share/color-schemes/
    ln -s ~/Projects/Imperator-dotfiles/Impr-theme/plasma/aurorae/Imperator ~/.local/share/aurorae/themes/
    ln -s ~/Projects/Imperator-dotfiles/Impr-theme/plasma/desktoptheme/imperator ~/.local/share/plasma/desktoptheme/
    ln -s ~/Projects/Imperator-dotfiles/Impr-theme/icons ~/.local/share/icons/Imperator

Then in System Settings: Colors -> Imperator Dark; Plasma Style ->
Imperator; Window Decorations -> Imperator; Icons -> Imperator.
Run `gtk-update-icon-cache -f -t ~/.local/share/icons/Imperator` after any
icon change (already done automatically by `tools/build-icons.sh`). Not
optional: verified live 2026-07-09 that fuzzel treats a theme with no cache
as entirely unusable and falls through `Inherits=` to char-white's
unrecolored originals for every icon - it does not rescan the directory the
way GTK's own `IconTheme` does.

## Test checklist

1. Colors: select scheme; check Dolphin list/selection (gold text on
   near-black ember, NOT gold background), tooltips, disabled text.
2. **AccentColor knob:** if Plasma tints too much chrome gold, delete the
   `AccentColor=255,215,0` line from the `.colors` file and re-apply.
   DecorationFocus/Selection carry the design on their own.
3. Plasma Style: panel and system tray popups must show square corners;
   active task = dark ember bg + 2px gold underline (bottom panels).
4. Window decoration: 34px flat titlebar, 1px amber frame when active,
   square corners, orange close-hover. This piece was authored blind
   (no KWin available at build time) — expect to iterate: check
   `journalctl --user -u plasma-kwin_wayland` for Aurorae errors and
   report visual deviations.
5. Icons: Dolphin sidebar, System Settings, tray, Kickoff — no white
   (uncolored) glyphs, no missing icons (char-white -> breeze-dark
   fallback chain covers gaps).

## Known limitations

- **Icon corners not straightened.** 25k SVGs; automated path rewriting
  was judged riskier than inherited rounding. Revisit per-icon if some
  glyph offends.
- **Decorative gradients in some char-white icons** (defs named
  `arrongin`, `aurora`, `fitdance`, ...) are left as-is; a handful of
  icons reference them.
- **Aurorae side-panel task underline**: the gold underline targets
  bottom panels (`focus-bottom`); vertical panels keep Breeze's edge
  placement, recolored.
- **Shadow corners in desktoptheme SVGs** stay rounded — they are blurred
  gradients where rounding is invisible; squaring them risks artifacts.
- **wlsunset under Plasma** fails by design (KWin lacks
  wlr-gamma-control); use Night Light in Plasma sessions.
