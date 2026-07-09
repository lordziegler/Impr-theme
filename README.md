# theme

## Overview

The cross-toolkit theming source of truth: a GTK2/3/4 theme, an icon theme, Qt5 (`Trolltech.conf`) and Qt6 (`qt6ct/`) color/style configuration, an `xsettingsd` bridge, and an `environment.d` snippet, all implementing the Imperator amber palette. Every GTK and Qt application on the system — not just the ones with a dedicated per-app README in this repo — inherits its look from this directory.

## Design Philosophy

- **One palette, propagated through each toolkit's native mechanism**, not a single custom CSS file apps are expected to import. GTK gets a real `index.theme` + per-version `gtk.css`; Qt6 gets a `qt6ct` color scheme + QSS stylesheet; Qt5/legacy KDE4-style apps get `Trolltech.conf`; anything reading XSETTINGS (XWayland clients via `xwayland-satellite`) gets `xsettingsd.conf`. Each toolkit is themed the way that toolkit actually expects to be themed.
- **KDE Frameworks as the live GTK/Qt bridge, not a build-time export.** `kde-gtk-config`'s `gtkconfig` kded6 module watches `kdeglobals` and pushes color changes into GTK live; this directory's `gtk-config/` is the *destination* of that sync, while `gtk-theme/` is the standalone, portable GTK theme package usable even without the KDE daemons running. See `kde-minimal-deps.md` for exactly which KDE pieces this depends on.
- **Icon theme inherits rather than replaces.** `icons/index.theme` declares `Inherits=char-white,breeze-dark,hicolor`. The char-white-derived categories (`actions`, `apps`, `devices`, `emblems`, `mimetypes`, `panel`, `status`) are recolored to the amber palette; **folder icons are inherited from char-white unchanged** (deliberately kept in char-white's original style); a small set of hand-made amber non-folder `places/*` icons (`user-home`, `user-trash`, `bookmarks`, `network-*`, `insync`) is provided on top. Anything not covered falls through to char-white, then Breeze Dark.
- **`GDK_SCALE`/DPI values are hardcoded, not auto-detected**, because `gtk-xft-dpi=98304` (96 × 1024, i.e. 96 DPI in Pango units) is tuned for the reference display — this is a deliberate fixed value, not a placeholder.
- **Color is defined once per session type and propagated by mechanism, not duplication.** In Plasma sessions, `plasma/colors/ImperatorDark.colors` is the single source: the desktoptheme and system icons follow it live via `ColorScheme-*` stylesheet classes, so those SVGs carry geometry edits only. Aurorae (which cannot read the scheme) is the one component with literal palette values.

## Key Features

- Full GTK2 (`gtkrc-2.0`, `gtk-theme/gtk-2.0/gtkrc`)/GTK3/GTK4 theme with dedicated window-control button assets (`gtk-config/gtk-3.0/assets/*.svg` — close/maximize/minimize in active/backdrop/hover states).
- Qt6 theming via `qt6ct`: `Fusion` base style + a custom QSS stylesheet + a dedicated color scheme file, plus matched font declarations for fixed and general fonts.
- Qt5/legacy `Trolltech.conf` including a full `KWinPalette`/`Palette\active`/`Palette\disabled`/`Palette\inactive` set — covers older or KDE4-style Qt applications that read this file directly instead of qt6ct.
- `xsettingsd.conf` mirrors the same theme name, cursor, DPI, and font settings via the XSETTINGS protocol for X11/XWayland clients.
- `environment.d/90-gtk-theme.conf` sets `GTK_THEME=Imperator` and `QT_QPA_PLATFORMTHEME=kde` as systemd user-environment variables, ensuring they're present even for processes not spawned by niri directly.
- Amber-recolored char-white icon categories (actions/apps/devices/emblems/mimetypes/panel/status) plus hand-made amber non-folder `places/*` icons; folder icons are inherited unchanged from char-white.

## Configuration Breakdown

| Path | Responsibility | Why it exists |
|---|---|---|
| `gtk-theme/` | Standalone, portable GTK2/3/4 theme (`index.theme` + per-version `gtk.css`) | Installable independently as `~/.themes/Imperator`, usable without any KDE daemon running |
| `gtk-config/gtk-3.0/`, `gtk-config/gtk-4.0/` | Live GTK settings (`settings.ini`), color variables (`colors.css`), compiled CSS (`gtk.css`), and window-decoration button assets | This is what actually ends up at `~/.config/gtk-3.0`/`~/.config/gtk-4.0` — the destination `kde-gtk-config`'s live sync writes to |
| `gtkrc-2.0` | GTK2 fallback settings for the small number of remaining GTK2 apps | GTK2 does not read `~/.config/gtk-3.0`-style settings; it needs its own top-level `~/.config/gtkrc-2.0` |
| `icons/` | The `Imperator` icon theme — inherits char-white, recolors the char-white-derived categories to amber and adds hand-made amber non-folder `places/*` icons; folder icons are inherited from char-white unchanged | Icon themes require a specific `index.theme` manifest declaring supported directories/sizes; this is a full, valid icon theme, not a loose collection of SVGs |
| `plasma/colors/ImperatorDark.colors` | Plasma 6 color scheme (kdeglobals format) | Single color source for Plasma sessions; desktoptheme + icons follow it via `ColorScheme-*` |
| `plasma/desktoptheme/imperator/` | Plasma Style (panel, dialogs, tooltips, task manager) | Geometry-only Breeze fork: squared corners; colors resolve from the scheme; missing files fall back to Breeze |
| `plasma/aurorae/Imperator/` | KWin window decoration | 34px flat titlebar, 1px frame, radius 0, line-glyph buttons; literal colors (Aurorae can't read the scheme) |
| `tools/` | Maintenance scripts (`square-plasma-svg.py`, `build-icons.sh`) | Regenerate the derived artifacts; both idempotent |
| `qt6ct/qt6ct.conf` | Qt6 Configuration Tool settings — active color scheme path, icon theme, `Fusion` style, stylesheet reference, font declarations | Read by any Qt6 app when `QT_QPA_PLATFORMTHEME` resolves to `qt6ct` (currently dormant in favor of `kde`, see Notes) |
| `qt6ct/colors/imperator.conf` | The actual Qt6 color-role palette (window/button/text/highlight colors) | Referenced by path from `qt6ct.conf`'s `color_scheme_path` |
| `qt6ct/qss/imperator.qss` | Qt stylesheet for widget-level styling beyond palette colors | Referenced by `qt6ct.conf`'s `stylesheet` key |
| `Trolltech.conf` | Legacy Qt5/KDE4-era `.qt` ini settings — GUI effects, KWin palette, full active/disabled/inactive `Palette` arrays, font | Some Qt5 and older KDE-integrated apps read this file directly rather than going through qt6ct |
| `xsettingsd.conf` | XSETTINGS-protocol key/value settings (theme name, DPI, cursor theme/size, font, toolbar style) | Propagates the same settings to XWayland/X11 clients via `xsettingsd`, which niri's `autostart.kdl` launches |
| `environment.d/90-gtk-theme.conf` | `GTK_THEME`/`QT_QPA_PLATFORMTHEME` as systemd user-environment variables | Guarantees these variables reach every process in the user's systemd/D-Bus activation environment, not just processes spawned directly by niri |
| `kde-minimal-deps.md` | Documents exactly which KDE Frameworks/Plasma packages are load-bearing for this theming pipeline versus incidental | Reference for reinstalling the system without pulling in the full `plasma-desktop`/`plasma-workspace` package groups |

## Dependencies

- GTK 3 and GTK 4 runtime libraries; GTK 2 only if legacy GTK2 apps are still in use
- `kde-gtk-config` + `kded6` (KDE Frameworks) — provides the live `kdeglobals → gtk-config/` sync (see `kde-minimal-deps.md`)
- `plasma-integration` — Qt6 `KDEPlasmaPlatformTheme6.so` platform-theme plugin, required for `QT_QPA_PLATFORMTHEME=kde` to take effect
- `qt6ct` — **not currently installed**; the `qt6ct/` config is kept as a documented fallback should `QT_QPA_PLATFORMTHEME` ever be switched away from `kde` (see Notes)
- `xsettingsd` — XSETTINGS daemon, launched by niri at session start
- `char-white` (AUR) — the primary inherited icon theme; supplies the folder icons unchanged and is the source the amber categories are recolored from. **Required.**
- `breeze-icons`, `breeze`, `breeze-cursors` — secondary icon fallback and the cursor theme

## Usage

`gtk-config/gtk-3.0/` and `gtk-config/gtk-4.0/` are deployed to `~/.config/gtk-3.0/` / `~/.config/gtk-4.0/`; `gtkrc-2.0` to `~/.config/gtkrc-2.0`; `gtk-theme/` to `~/.themes/Imperator/`; `icons/` to `~/.local/share/icons/Imperator/`; `qt6ct/` to `~/.config/qt6ct/`; `Trolltech.conf` to `~/.config/Trolltech.conf`; `xsettingsd.conf` to `~/.config/xsettingsd/xsettingsd.conf`; `environment.d/90-gtk-theme.conf` to `~/.config/environment.d/90-gtk-theme.conf`. All are read passively by their respective toolkits/daemons at process start or on live config-reload (GTK settings and XSETTINGS values can update running apps without a restart; Qt apps generally require relaunch).

Plasma-session artifacts: `plasma/colors/ImperatorDark.colors` → `~/.local/share/color-schemes/`; `plasma/aurorae/Imperator/` → `~/.local/share/aurorae/themes/Imperator/`; `plasma/desktoptheme/imperator/` → `~/.local/share/plasma/desktoptheme/imperator/`. See `plasma-theme-notes.md` for the full deploy-and-test procedure.

## Customization

- **Global palette change**: update `gtk-config/*/colors.css`, `qt6ct/colors/imperator.conf`, and `Trolltech.conf`'s `Palette\*` lines together — there is no single shared palette file all three toolkits read from; each toolkit's color format is independent.
- **Icon set**: add or replace SVGs under `icons/places/<size>/`, keeping the naming convention (`folder-<name>.svg` / `folder-<name>-symbolic.svg`) and registering new sizes in `icons/index.theme`'s `Directories` list if introducing a new size bucket.
- **Cursor theme**: `gtk-cursor-theme-name`/`gtk-cursor-theme-size` in the GTK settings files, `Gtk/CursorThemeName`/`Net/CursorBlink*` in `xsettingsd.conf`, and `CursorTheme` in `gtk-theme/index.theme`'s `X-GNOME-Metatheme` section — all three need updating together for a fully consistent cursor swap.
- **Switching Qt theming backend**: change `QT_QPA_PLATFORMTHEME` in `environment.d/90-gtk-theme.conf` from `kde` to `qt6ct` to make the dormant `qt6ct/` configuration take effect instead of `plasma-integration`.

## Performance Considerations

- The icon theme inherits rather than reimplements the full Breeze set — this keeps the icon cache (`icons/icon-theme.cache`) small and icon lookups fast, since only the small `places/*` override set needs checking before falling through to the inherited theme.
- `xsettingsd` is a lightweight, long-running daemon with negligible idle cost; it only does work on an actual XSETTINGS value change, not continuously.
- GTK's live settings reload (via the `colorreload-gtk-module`/`kde-gtk-config` sync) triggers a theme re-application in every running GTK app when `kdeglobals` changes — this is a real, if infrequent, per-app redraw cost, only paid when the user actually changes the system color scheme.

## Notes

- **`qt6ct` is currently a dormant fallback, not the active Qt6 theming path.** `QT_QPA_PLATFORMTHEME=kde` (set in `niri/environment.kdl` and `environment.d/90-gtk-theme.conf`) routes Qt6 theming through `plasma-integration`'s platform-theme plugin instead. The `qt6ct/` configuration in this directory only takes effect if that environment variable is changed to `qt6ct`.
- **`xdg-desktop-portal-kde` is installed as a hard dependency of `plasma-integration` but never actually activates as a portal backend** — the active portals are `gnome;gtk` per `/usr/share/xdg-desktop-portal/niri-portals.conf`. See `kde-minimal-deps.md` for the full evidence trail and the minimal package list needed to reproduce this setup without installing full KDE Plasma.
- Icon theme `Inherits=char-white,breeze-dark,hicolor` means this theme **falls back to char-white (then Breeze Dark)** for anything it doesn't override — including folder icons, which are inherited from char-white unchanged. This is intentional scope-limiting, not missing coverage.
- Font DPI (`gtk-xft-dpi=98304` / `Gdk/UnscaledDPI 98304`) is a fixed value tuned to a specific display; deploying on a different monitor/resolution may require recalculating this value (DPI × 1024).
