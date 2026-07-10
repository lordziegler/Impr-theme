# theme

## Overview

The cross-toolkit theming source of truth: a GTK2/3/4 theme, an icon theme, Qt5 (`Trolltech.conf`) and Qt6 (`qt6ct/`) color/style configuration, an `xsettingsd` bridge, and an `environment.d` snippet, all implementing the Imperator amber palette. Every GTK and Qt application on the system — not just the ones with a dedicated per-app README in this repo — inherits its look from this directory.

## Design Philosophy

- **One palette, propagated through each toolkit's native mechanism**, not a single custom CSS file apps are expected to import. GTK gets a real `index.theme` + per-version `gtk.css`; Qt6 gets a `qt6ct` color scheme applied through the `breeze` QStyle; Qt5/legacy KDE4-style apps get `Trolltech.conf`; anything reading XSETTINGS (XWayland clients via `xwayland-satellite`) gets `xsettingsd.conf`. Each toolkit is themed the way that toolkit actually expects to be themed.
- **Static deployment, no live-sync daemon.** This is a minimal Niri-only setup with no KDE Frameworks bridge — no `kde-gtk-config`, `kded6`, or `plasma-kactivitymanagerd` (deliberately not installed; `qt6ct` is the active Qt theming path specifically to avoid `plasma-integration`'s hard dependency on `plasma-workspace`, see `niri/environment.kdl`). `gtk-config/` and `gtk-theme/` are static, symlinked config with no daemon pushing live updates; a palette change is applied by editing the repo and relaunching the app. `gtk-theme/gtk-{3,4}.0/gtk.css` is fully self-contained — it does not `@import` any external theme package, since this system has no loose Adwaita/Breeze `gtk.css` to import from (GTK3/4 ship Adwaita as a compiled GResource, not a loose file). See `kde-minimal-deps.md` for the full minimal package list.
- **Icon theme inherits rather than replaces, but color is always baked in statically.** `icons/index.theme` declares `Inherits=char-white,breeze-dark,hicolor`. The char-white-derived categories (`actions`, `apps`, `devices`, `emblems`, `mimetypes`, `panel`, `status`) plus every `places/` `folder-*`/`user-*` semantic icon char-white ships — **derived dynamically at build time from char-white's own `places/16/` directory**, not a hand-picked list, excluding only the literal color-tag folders (`folder-red`, `folder-blue`, ...) that Dolphin's manual per-folder coloring feature needs to keep their real color — are recolored to the amber palette by directly rewriting each SVG's own embedded `<style id="current-color-scheme">` block. Dynamic derivation exists because KDE assigns heuristic icon names per folder (e.g. `folder-script` auto-assigned to a folder full of shell scripts, via `~/.local/share/user-places.xbel` or a `.directory` file's `Icon=` key) — any name missing from Imperator falls straight through `Inherits=` to an unrecolored char-white original, which a fixed allow-list could never fully anticipate. A small set of genuinely hand-made amber non-folder `places/*` icons (`user-trash`, `bookmarks`, `network-*`, `insync`) is provided on top with literal hex fills. Anything not in either set falls through to char-white, then Breeze Dark, unrecolored. **Earlier design assumed KDE would dynamically tint `ColorScheme-Text`/`currentColor` icons live from the active color scheme and left these as raw char-white originals for that reason — verified false in this minimal setup** (no `plasma-integration` means no `KIconEngine` to do that substitution, confirmed on a real Dolphin/Filelight session with `kdeglobals` correctly set to `ImperatorDark`: icons still rendered in char-white's literal default `#bbccdd`). Static recoloring is the only mechanism proven to work here, and it's what's used everywhere in this icon theme now. **`tools/build-icons.sh` also fully refreshes the char-white-derived categories from whatever char-white version is currently installed** — this local copy can drift stale after a char-white package update (verified: 3704 missing `apps/16` icons found stale before a rerun), so rerun the script after updating the `char-white` package.
- **`GDK_SCALE`/DPI values are hardcoded, not auto-detected**, because `gtk-xft-dpi=98304` (96 × 1024, i.e. 96 DPI in Pango units) is tuned for the reference display — this is a deliberate fixed value, not a placeholder.
- **Color is defined once per session type and propagated by mechanism, not duplication.** In Plasma sessions, `plasma/colors/ImperatorDark.colors` is the single source: the desktoptheme and system icons follow it live via `ColorScheme-*` stylesheet classes, so those SVGs carry geometry edits only. Aurorae (which cannot read the scheme) is the one component with literal palette values.

## Key Features

- Full GTK2 (`gtkrc-2.0`, `gtk-theme/gtk-2.0/gtkrc`)/GTK3/GTK4 theme with dedicated window-control button assets (`gtk-config/gtk-3.0/assets/*.svg` — close/maximize/minimize in active/backdrop/hover states).
- Qt6 theming via `qt6ct`: `breeze` QStyle + a dedicated color scheme file, plus matched font declarations for fixed and general fonts. **Changed 2026-07-09**: previously `style=Fusion` plus a custom `imperator.qss` stylesheet (`qt6ct/qss/imperator.qss`, now unused/kept for reference) — verified in a live Dolphin session that this left the whole window unstyled (default light Fusion palette) despite `kdeglobals` and every env var being correct. KDE Frameworks 6 apps apply their palette via `KColorSchemeManager`, which needs a QStyle that reads `kdeglobals` natively; `breeze` (the QStyle plugin only, not `plasma-integration`) is that QStyle.
- Qt5/legacy `Trolltech.conf` including a full `KWinPalette`/`Palette\active`/`Palette\disabled`/`Palette\inactive` set — covers older or KDE4-style Qt applications that read this file directly instead of qt6ct.
- `xsettingsd.conf` mirrors the same theme name, cursor, DPI, and font settings via the XSETTINGS protocol for X11/XWayland clients.
- `environment.d/90-gtk-theme.conf` sets `GTK_THEME=Imperator` and `QT_QPA_PLATFORMTHEME=qt6ct` as systemd user-environment variables, mirroring the same two keys `niri/environment.kdl` sets for niri-spawned processes — kept in sync by hand, covers processes activated by systemd `--user`/D-Bus instead.
- Amber-recolored char-white icon categories (actions/apps/devices/emblems/mimetypes/panel/status), every char-white `places/` `folder-*`/`user-*` semantic icon except the literal color-tag folders (derived dynamically by `tools/build-icons.sh`, not a fixed list — see Design Philosophy), plus a small set of genuinely hand-made amber `places/*` icons (`user-trash`, `bookmarks`, `network-*`, `insync`); everything else not covered falls through to char-white unrecolored via `Inherits=`.

## Configuration Breakdown

| Path | Responsibility | Why it exists |
|---|---|---|
| `gtk-theme/` | Standalone, portable, self-contained GTK2/3/4 theme (`index.theme` + per-version `gtk.css`) | Installable independently as `~/.themes/Imperator`; `gtk.css` has no `@import` of any external theme package, so nothing else needs to be installed for it to render fully |
| `gtk-config/gtk-3.0/`, `gtk-config/gtk-4.0/` | Static GTK settings (`settings.ini`), color variables (`colors.css`), compiled CSS (`gtk.css`), and window-decoration button assets | This is what actually ends up at `~/.config/gtk-3.0`/`~/.config/gtk-4.0` — deployed once, edited in place; no daemon writes to it |
| `gtkrc-2.0` | GTK2 fallback settings for the small number of remaining GTK2 apps | GTK2 does not read `~/.config/gtk-3.0`-style settings; it needs its own top-level `~/.config/gtkrc-2.0` |
| `icons/` | The `Imperator` icon theme — inherits char-white, statically recolors the char-white-derived categories plus the generic `folder`/`inode-directory` icons to amber, and adds hand-made amber non-folder `places/*` icons | Icon themes require a specific `index.theme` manifest declaring supported directories/sizes; this is a full, valid icon theme, not a loose collection of SVGs |
| `plasma/colors/ImperatorDark.colors` | Plasma 6 color scheme (kdeglobals format) | Single color source for Plasma sessions; desktoptheme + icons follow it via `ColorScheme-*` |
| `plasma/desktoptheme/imperator/` | Plasma Style (panel, dialogs, tooltips, task manager) | Geometry-only Breeze fork: squared corners; colors resolve from the scheme; missing files fall back to Breeze |
| `plasma/aurorae/Imperator/` | KWin window decoration | 34px flat titlebar, 1px frame, radius 0, line-glyph buttons; literal colors (Aurorae can't read the scheme) |
| `tools/` | Maintenance scripts (`square-plasma-svg.py`, `build-icons.sh`) | Regenerate the derived artifacts; both idempotent |
| `qt6ct/qt6ct.conf` | Qt6 Configuration Tool settings — active color scheme path, icon theme, `breeze` style, font declarations | Read by any Qt6 app; `QT_QPA_PLATFORMTHEME=qt6ct` is the active path (set in `niri/environment.kdl` and `environment.d/90-gtk-theme.conf`) |
| `qt6ct/colors/imperator.conf` | The actual Qt6 color-role palette (window/button/text/highlight colors) | Referenced by path from `qt6ct.conf`'s `color_scheme_path` |
| `qt6ct/qss/imperator.qss` | Unused legacy Qt stylesheet from the pre-2026-07-09 `Fusion`-based approach | Kept for reference only; `qt6ct.conf`'s `stylesheet` key is now blank — `breeze` QStyle covers this |
| `Trolltech.conf` | Legacy Qt5/KDE4-era `.qt` ini settings — GUI effects, KWin palette, full active/disabled/inactive `Palette` arrays, font | Some Qt5 and older KDE-integrated apps read this file directly rather than going through qt6ct |
| `xsettingsd.conf` | XSETTINGS-protocol key/value settings (theme name, DPI, cursor theme/size, font, toolbar style) | Propagates the same settings to XWayland/X11 clients via `xsettingsd`, which niri's `autostart.kdl` launches |
| `environment.d/90-gtk-theme.conf` | `GTK_THEME`/`QT_QPA_PLATFORMTHEME` as systemd user-environment variables | Guarantees these variables reach every process in the user's systemd/D-Bus activation environment, not just processes spawned directly by niri |
| `kde-minimal-deps.md` | Documents exactly which KDE Frameworks/Plasma packages are load-bearing for this theming pipeline versus incidental | Reference for reinstalling the system without pulling in the full `plasma-desktop`/`plasma-workspace` package groups |

## Dependencies

Minimal-dependency setup, deliberately without any KDE Frameworks bridge. See
`kde-minimal-deps.md` for the full rationale and a checklist to verify none of
the excluded packages crept back in.

- GTK 3 and GTK 4 runtime libraries; GTK 2 only if legacy GTK2 apps are still in use
- `qt6-base` + `qt6ct` — active Qt6 theming path via `QT_QPA_PLATFORMTHEME=qt6ct`
- `xsettingsd` — XSETTINGS daemon, launched by niri at session start
- `xdg-desktop-portal` + `xdg-desktop-portal-gtk` — active portal backend (confirmed running; no `-kde` portal involved)
- `char-white` (AUR) — the primary inherited icon theme; the source every recolored category (including `places/folder.svg`/`places/inode-directory.svg`) is derived from, and the fallback for anything this theme doesn't cover. **Required.**
- `breeze-icons`, `breeze-cursors` — secondary icon fallback and the cursor theme
- `breeze` — Qt6 QStyle plugin (`qt6ct.conf`'s `style=breeze`), **required** for KDE Frameworks 6 apps (Dolphin, Filelight...) to render with the Imperator palette at all; not `plasma-integration`, no `plasma-workspace` pulled in

**Deliberately not installed**: `plasma-integration`, `kde-gtk-config`, `kded`/`kded6`, `plasma-kactivitymanagerd`, `xdg-desktop-portal-kde`, Kvantum, `qt5ct` — none of these are load-bearing for this theming pipeline; installing any of them would only add dependency weight (`plasma-integration` in particular drags in `plasma-workspace`). See `kde-minimal-deps.md` for what each one would have done and why it's unnecessary here.

## Usage

`gtk-config/gtk-3.0/` and `gtk-config/gtk-4.0/` are deployed to `~/.config/gtk-3.0/` / `~/.config/gtk-4.0/`; `gtkrc-2.0` to `~/.config/gtkrc-2.0`; `gtk-theme/` to `~/.themes/Imperator/`; `icons/` to `~/.local/share/icons/Imperator/`; `qt6ct/` to `~/.config/qt6ct/`; `Trolltech.conf` to `~/.config/Trolltech.conf`; `xsettingsd.conf` to `~/.config/xsettingsd/xsettingsd.conf`; `environment.d/90-gtk-theme.conf` to `~/.config/environment.d/90-gtk-theme.conf`. All are read passively by their respective toolkits/daemons at process start or on live config-reload (GTK settings and XSETTINGS values can update running apps without a restart; Qt apps generally require relaunch).

Plasma-session artifacts: `plasma/colors/ImperatorDark.colors` → `~/.local/share/color-schemes/`; `plasma/aurorae/Imperator/` → `~/.local/share/aurorae/themes/Imperator/`; `plasma/desktoptheme/imperator/` → `~/.local/share/plasma/desktoptheme/imperator/`. See `plasma-theme-notes.md` for the full deploy-and-test procedure.

## Customization

- **Global palette change**: update `gtk-config/*/colors.css`, `qt6ct/colors/imperator.conf`, and `Trolltech.conf`'s `Palette\*` lines together — there is no single shared palette file all three toolkits read from; each toolkit's color format is independent.
- **Icon set**: the genuinely hand-made `places/*` icons (`user-trash`, `bookmarks`, `network-*`, `insync`) use literal hex fills — add or replace SVGs directly under `icons/places/<size>/`. Everything else (the char-white-derived categories and the full `places/` `folder-*`/`user-*` semantic set) is regenerated by `tools/build-icons.sh` automatically from whatever char-white currently ships — to exclude a name (e.g. a new color-tag folder char-white adds), add it to the script's `COLOR_TAG_EXCLUDE` set and rerun; nothing else needs hand-editing. `icons/index.theme`'s `Directories` list is also regenerated from whatever's actually on disk — don't hand-edit it.
- **Cursor theme**: `gtk-cursor-theme-name`/`gtk-cursor-theme-size` in the GTK settings files, `Gtk/CursorThemeName`/`Net/CursorBlink*` in `xsettingsd.conf`, and `CursorTheme` in `gtk-theme/index.theme`'s `X-GNOME-Metatheme` section — all three need updating together for a fully consistent cursor swap.
- **`QT_QPA_PLATFORMTHEME` is `qt6ct` in both `niri/environment.kdl` and `environment.d/90-gtk-theme.conf`** — change it in both places together if ever switching Qt theming backend; leaving them out of sync means Qt apps theme differently depending on how they were spawned.

## Performance Considerations

- The icon theme inherits rather than reimplements the full char-white/Breeze set — this keeps the icon cache (`icons/icon-theme.cache`, gitignored, regenerate with `gtk-update-icon-cache -t -f icons` after any icon change) small and icon lookups fast, since only the actively-themed categories need checking before falling through to the inherited theme for everything else.
- `xsettingsd` is a lightweight, long-running daemon with negligible idle cost; it only does work on an actual XSETTINGS value change, not continuously.
- GTK settings changes (via `gtk-update-icon-cache`/relaunching apps) only cost a redraw when something actually changed — there's no background daemon polling for changes.

## Notes

- **`qt6ct` is the active Qt6 theming path**, via `QT_QPA_PLATFORMTHEME=qt6ct` (set in both `niri/environment.kdl` and `environment.d/90-gtk-theme.conf`). `plasma-integration`/`QT_QPA_PLATFORMTHEME=kde` is deliberately not used — it would pull `plasma-workspace` in as a hard dependency for no benefit in a Niri-only session.
- **The active portal backend is `xdg-desktop-portal-gtk`**, confirmed running; there is no `xdg-desktop-portal-kde` installed in this setup. See `kde-minimal-deps.md` for the full minimal package list and why the KDE Frameworks bridge this repo used in an earlier iteration was dropped.
- Icon theme `Inherits=char-white,breeze-dark,hicolor` means this theme **falls back to char-white (then Breeze Dark), unrecolored,** for anything it doesn't override. Every char-white `places/` `folder-*`/`user-*` name is overridden (statically recolored, see Design Philosophy) except the literal color-tag folders, precisely because KDE assigns these names heuristically per folder and any gap in coverage was visibly wrong in practice (grey-blue folders next to amber ones). Icons outside `places/` and outside the derived categories still fall through unrecolored; that remains intentional scope-limiting, not missing coverage.
- Font DPI (`gtk-xft-dpi=98304` / `Gdk/UnscaledDPI 98304`) is a fixed value tuned to a specific display; deploying on a different monitor/resolution may require recalculating this value (DPI × 1024).
