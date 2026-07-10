#!/usr/bin/env bash
# install.sh — reproducible installer for the Imperator GTK/Qt theme under niri.
#
# Arch / CachyOS only (pacman + an AUR helper). Idempotent: safe to re-run.
# Installs the load-bearing dependencies, deploys every toolkit config to its
# expected location, and applies the theme to the running session. Pass
# --uninstall to revert using the most recent backup.
#
#   tools/install.sh              full install + live apply
#   tools/install.sh --no-deps    skip the package-manager step
#   tools/install.sh --uninstall  restore the latest backup and remove symlinks
#   tools/install.sh --help
#
# GTK config is COPIED (not symlinked) into ~/.config/gtk-{3,4}.0 — GTK is the
# deliberate exception to this repo's symlink convention, so a `git pull`
# can't silently change live GTK settings without re-running this installer.
# (No kde-gtk-config daemon is involved: it's deliberately not installed,
# see kde-minimal-deps.md.) Everything else is symlinked back to the repo so
# `git pull` updates the live theme immediately.
set -euo pipefail

# ---------------------------------------------------------------------------
# Paths & constants
# ---------------------------------------------------------------------------
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}"
DATA="${XDG_DATA_HOME:-$HOME/.local/share}"
SCHEME_NAME="ImperatorDark"           # kdeglobals ColorScheme value
THEME_NAME="Imperator"                # GTK/icon theme name
STAMP="$(date +%Y%m%d-%H%M%S)"
BACKUP="$HOME/imperator-theme-backup-$STAMP"

# Minimal set for niri (see kde-minimal-deps.md for the full rationale and
# what's deliberately excluded: kde-gtk-config, kded6, plasma-kactivitymanagerd,
# the full plasma-desktop/plasma-workspace/kwin/plasmashell shell). Corrected
# 2026-07-09: plasma-integration is REQUIRED, not excluded - qt6ct alone was
# verified live to never theme KDE Frameworks 6 apps (Dolphin, Filelight)
# outside a Plasma session, and plasma-integration's currently packaged
# version does not pull plasma-workspace (143 KiB, KF6 libs only). qt6ct
# stays installed too as a dormant fallback (see qt6ct/qt6ct.conf) in case
# QT_QPA_PLATFORMTHEME is ever switched away from kde again.
PACMAN_PKGS=(plasma-integration qt6ct xsettingsd
             breeze breeze-icons breeze-gtk)
AUR_PKGS=(char-white)                 # primary inherited icon theme (folders)

# ---------------------------------------------------------------------------
# Output helpers
# ---------------------------------------------------------------------------
c_reset=$'\e[0m'; c_bold=$'\e[1m'; c_amber=$'\e[33m'; c_red=$'\e[31m'; c_dim=$'\e[2m'
log()  { printf '%s==>%s %s\n' "$c_amber$c_bold" "$c_reset" "$*"; }
info() { printf '    %s\n' "$*"; }
warn() { printf '%s!! %s%s\n' "$c_red" "$*" "$c_reset" >&2; }
die()  { printf '%s!! %s%s\n' "$c_red" "$*" "$c_reset" >&2; exit 1; }

# ---------------------------------------------------------------------------
# Preconditions
# ---------------------------------------------------------------------------
require_arch() {
  command -v pacman >/dev/null 2>&1 \
    || die "This installer targets Arch/CachyOS (pacman not found). Deploy manually per README.md 'Usage'."
}

aur_helper() {
  for h in paru yay; do command -v "$h" >/dev/null 2>&1 && { echo "$h"; return; }; done
  return 1
}

# ---------------------------------------------------------------------------
# Dependencies
# ---------------------------------------------------------------------------
install_deps() {
  log "Installing dependencies (pacman will ask for sudo/confirmation)"
  sudo pacman -S --needed "${PACMAN_PKGS[@]}"

  local helper
  if helper="$(aur_helper)"; then
    log "Installing AUR packages via $helper: ${AUR_PKGS[*]}"
    "$helper" -S --needed "${AUR_PKGS[@]}"
  else
    warn "No AUR helper (paru/yay) found — cannot auto-install: ${AUR_PKGS[*]}"
    warn "char-white is REQUIRED (folder icons + amber source). Install it, then re-run."
    if [ ! -d /usr/share/icons/char-white ]; then
      die "char-white missing and no AUR helper — aborting."
    fi
  fi
  [ -d /usr/share/icons/char-white ] \
    || die "char-white did not install to /usr/share/icons/char-white — aborting."
}

# ---------------------------------------------------------------------------
# Backups
# ---------------------------------------------------------------------------
# Copy a real (non-symlink) path into the backup tree, preserving location.
backup_real() {
  local target="$1"
  [ -e "$target" ] || return 0
  [ -L "$target" ] && return 0            # our own symlink — nothing to save
  local rel="${target#"$HOME"/}"
  local dest="$BACKUP/$rel"
  mkdir -p "$(dirname "$dest")"
  cp -a "$target" "$dest"
  info "backed up $target"
}

capture_backups() {
  mkdir -p "$BACKUP"
  log "Backing up existing config to $BACKUP"
  backup_real "$CONFIG/kdeglobals"
  backup_real "$CONFIG/gtk-3.0"
  backup_real "$CONFIG/gtk-4.0"
  backup_real "$CONFIG/gtkrc-2.0"
  backup_real "$CONFIG/Trolltech.conf"
  backup_real "$CONFIG/xsettingsd/xsettingsd.conf"
  backup_real "$CONFIG/qt6ct"
  backup_real "$CONFIG/environment.d/90-gtk-theme.conf"
  write_revert_script
}

# Generate a self-contained REVERT.sh capturing the pre-install session state.
write_revert_script() {
  local prev_icon prev_gtk prev_color
  prev_icon="$(gsettings get org.gnome.desktop.interface icon-theme 2>/dev/null || echo "''")"
  prev_gtk="$(gsettings get org.gnome.desktop.interface gtk-theme 2>/dev/null || echo "''")"
  prev_color="$(gsettings get org.gnome.desktop.interface color-scheme 2>/dev/null || echo "''")"

  cat > "$BACKUP/REVERT.sh" <<REVERT
#!/usr/bin/env bash
# Auto-generated revert for the Imperator install of $STAMP.
# Restores the files backed up alongside this script and removes the symlinks
# the installer created. Re-runnable.
set -euo pipefail
B="\$(cd "\$(dirname "\${BASH_SOURCE[0]}")" && pwd)"
CONFIG="${CONFIG}"
DATA="${DATA}"

echo "Restoring backed-up files from \$B ..."
# Restore any real files captured at install time (mirrors \$HOME layout).
if command -v rsync >/dev/null 2>&1; then
  find "\$B" -mindepth 1 -maxdepth 1 ! -name 'REVERT.sh' -printf '%f\0' \\
    | xargs -0 -I{} rsync -a "\$B/{}" "$HOME/{}"
else
  find "\$B" -mindepth 1 -maxdepth 1 ! -name 'REVERT.sh' -exec cp -a {} "$HOME/" \\;
fi

echo "Removing installer symlinks ..."
for l in \\
  "\$DATA/icons/${THEME_NAME}" \\
  "\$DATA/themes/${THEME_NAME}" \\
  "\$DATA/aurorae/themes/${THEME_NAME}" \\
  "\$DATA/plasma/desktoptheme/imperator" \\
  "\$DATA/color-schemes/${SCHEME_NAME}.colors" \\
  "\$CONFIG/qt6ct" \\
  "\$CONFIG/Trolltech.conf" \\
  "\$CONFIG/xsettingsd/xsettingsd.conf" \\
  "\$CONFIG/environment.d/90-gtk-theme.conf"; do
  [ -L "\$l" ] && { rm -f "\$l"; echo "  removed \$l"; }
done

echo "Restoring gsettings ..."
gsettings set org.gnome.desktop.interface icon-theme   ${prev_icon} 2>/dev/null || true
gsettings set org.gnome.desktop.interface gtk-theme    ${prev_gtk} 2>/dev/null || true
gsettings set org.gnome.desktop.interface color-scheme ${prev_color} 2>/dev/null || true

command -v kbuildsycoca6 >/dev/null 2>&1 && kbuildsycoca6 >/dev/null 2>&1 || true
command -v systemctl >/dev/null 2>&1 && systemctl --user restart xsettingsd.service 2>/dev/null || true
echo "Revert complete. Relaunch GTK/Qt apps to see the previous theme."
REVERT
  chmod +x "$BACKUP/REVERT.sh"
  info "wrote $BACKUP/REVERT.sh"
}

# ---------------------------------------------------------------------------
# Deploy
# ---------------------------------------------------------------------------
# Symlink SRC -> DST, replacing whatever is at DST (backup already taken).
link() {
  local src="$1" dst="$2"
  [ -e "$src" ] || { warn "source missing, skipping: $src"; return 0; }
  mkdir -p "$(dirname "$dst")"
  rm -rf "$dst"
  ln -sfn "$src" "$dst"
  info "linked $dst -> $src"
}

# Copy SRC dir/file -> DST (used only for the GTK config exception).
copy() {
  local src="$1" dst="$2"
  [ -e "$src" ] || { warn "source missing, skipping: $src"; return 0; }
  mkdir -p "$(dirname "$dst")"
  rm -rf "$dst"
  cp -a "$src" "$dst"
  info "copied $dst"
}

deploy() {
  log "Deploying theme files"

  # --- Symlinked (portable) artifacts -------------------------------------
  link "$REPO/icons"                          "$DATA/icons/$THEME_NAME"
  link "$REPO/gtk-theme"                       "$DATA/themes/$THEME_NAME"
  link "$REPO/qt6ct"                           "$CONFIG/qt6ct"
  link "$REPO/Trolltech.conf"                  "$CONFIG/Trolltech.conf"
  link "$REPO/xsettingsd.conf"                 "$CONFIG/xsettingsd/xsettingsd.conf"
  link "$REPO/environment.d/90-gtk-theme.conf" "$CONFIG/environment.d/90-gtk-theme.conf"

  # Plasma-session artifacts (harmless under niri; used if you ever run Plasma)
  link "$REPO/plasma/colors/$SCHEME_NAME.colors" "$DATA/color-schemes/$SCHEME_NAME.colors"
  link "$REPO/plasma/aurorae/Imperator"          "$DATA/aurorae/themes/$THEME_NAME"
  link "$REPO/plasma/desktoptheme/imperator"     "$DATA/plasma/desktoptheme/imperator"

  # --- Copied GTK config (the symlink exception) --------------------------
  copy "$REPO/gtk-config/gtk-3.0" "$CONFIG/gtk-3.0"
  copy "$REPO/gtk-config/gtk-4.0" "$CONFIG/gtk-4.0"
  copy "$REPO/gtkrc-2.0"          "$CONFIG/gtkrc-2.0"
}

# ---------------------------------------------------------------------------
# Live apply
# ---------------------------------------------------------------------------
apply_colorscheme() {
  local colors="$REPO/plasma/colors/$SCHEME_NAME.colors"
  if command -v plasma-apply-colorscheme >/dev/null 2>&1; then
    info "applying colour scheme via plasma-apply-colorscheme"
    if plasma-apply-colorscheme "$SCHEME_NAME" >/dev/null 2>&1 \
       || plasma-apply-colorscheme "$colors" >/dev/null 2>&1; then
      return 0
    fi
    warn "plasma-apply-colorscheme failed; merging into kdeglobals directly"
  fi
  # Fallback (no plasma-workspace): merge the .colors groups into kdeglobals
  # and set ColorScheme + icon theme directly. This is what makes the theme
  # reproducible on a minimal KDE-bridge install.
  info "merging $SCHEME_NAME into kdeglobals directly"
  python3 - "$colors" "$CONFIG/kdeglobals" "$SCHEME_NAME" "$THEME_NAME" <<'PY'
import sys, configparser
colors, kdeglobals, scheme, icon = sys.argv[1:5]
def load(path):
    cp = configparser.RawConfigParser(strict=False)
    cp.optionxform = str            # preserve key case (KDE is case-sensitive)
    try: cp.read(path, encoding='utf-8')
    except FileNotFoundError: pass
    return cp
src, dst = load(colors), load(kdeglobals)
# Overwrite every [Colors:*] / [General]-style group the scheme defines.
for sect in src.sections():
    if not dst.has_section(sect):
        dst.add_section(sect)
    for k, v in src.items(sect):
        dst.set(sect, k, v)
if not dst.has_section('General'):
    dst.add_section('General')
dst.set('General', 'ColorScheme', scheme)
if not dst.has_section('Icons'):
    dst.add_section('Icons')
dst.set('Icons', 'Theme', icon)
with open(kdeglobals, 'w', encoding='utf-8') as f:
    dst.write(f, space_around_delimiters=False)
print('    kdeglobals updated')
PY
}

apply_live() {
  log "Applying to the running session"

  if command -v gsettings >/dev/null 2>&1; then
    gsettings set org.gnome.desktop.interface icon-theme   "$THEME_NAME" 2>/dev/null || true
    gsettings set org.gnome.desktop.interface gtk-theme    "$THEME_NAME" 2>/dev/null || true
    gsettings set org.gnome.desktop.interface color-scheme 'prefer-dark' 2>/dev/null || true
    info "gsettings icon/gtk theme set to $THEME_NAME"
  fi

  apply_colorscheme

  # Regenerate the icon cache after any icon change. This is required, not
  # optional: verified live 2026-07-09 that fuzzel (unlike GTK's own
  # IconTheme, which tolerates a missing/stale cache by rescanning the
  # directory) does NOT fall back to a live directory scan when
  # icon-theme.cache is absent - it silently treats the whole theme as
  # unusable and falls through Inherits= to char-white's unrecolored
  # originals for every icon. An earlier version of this script deleted the
  # cache instead, based on a misread of `strings | grep` output against the
  # binary cache format (a hash table with an offset-addressed string pool,
  # not necessarily null-terminated the way `strings` assumes) that looked
  # like missing entries but wasn't actually evidence of corruption.
  command -v gtk-update-icon-cache >/dev/null 2>&1 \
    && gtk-update-icon-cache -f -t "$REPO/icons" >/dev/null 2>&1 || true
  command -v kbuildsycoca6 >/dev/null 2>&1 && { kbuildsycoca6 >/dev/null 2>&1 && info "rebuilt KDE sycoca cache"; } || true

  # Restart xsettingsd (XWayland clients) and refresh the systemd user environment.
  # NOTE: `pkill -HUP` looks like the natural "reload" nudge and the packaged
  # unit's ExecReload agrees (`kill -HUP $MAINPID`), but this xsettingsd build
  # doesn't survive SIGHUP — it just dies, and with no Restart= it stays down.
  # Go through systemd instead so it's supervised back up.
  if command -v systemctl >/dev/null 2>&1; then
    systemctl --user restart xsettingsd.service 2>/dev/null && info "restarted xsettingsd" || true
    systemctl --user import-environment GTK_THEME QT_QPA_PLATFORMTHEME 2>/dev/null || true
  fi
}

# ---------------------------------------------------------------------------
# Post-install checklist (from kde-minimal-deps.md)
# ---------------------------------------------------------------------------
checklist() {
  log "Post-install checklist"
  local ok=0 bad=0
  chk() { if eval "$2" >/dev/null 2>&1; then info "✓ $1"; ok=$((ok+1)); else warn "✗ $1"; bad=$((bad+1)); fi; }
  chk "plasma-integration installed"       "pacman -Qi plasma-integration"
  chk "KDE Qt6 platform theme plugin present" \
      "[ -e /usr/lib/qt6/plugins/platformthemes/KDEPlasmaPlatformTheme6.so ]"
  chk "xsettingsd running"                 "pgrep -x xsettingsd"
  chk "QT_QPA_PLATFORMTHEME == kde"        "[ \"\${QT_QPA_PLATFORMTHEME:-}\" = kde ]"
  chk "Imperator icon theme resolvable"    "[ -e \"$DATA/icons/$THEME_NAME/index.theme\" ]"
  chk "kdeglobals ColorScheme == $SCHEME_NAME" \
      "grep -q '^ColorScheme=$SCHEME_NAME' \"$CONFIG/kdeglobals\""
  printf '\n'
  log "Done: $ok ok, $bad need attention. Backup + revert: $BACKUP/REVERT.sh"
  info "Relaunch GTK/Qt apps to fully pick up the theme (icons/colours mostly hot-reload;"
  info "GTK theme dir + some Qt apps need a restart). QT_QPA_PLATFORMTHEME needs a fresh login"
  info "if it wasn't already exported in this session."
}

# ---------------------------------------------------------------------------
# Uninstall
# ---------------------------------------------------------------------------
uninstall() {
  require_arch
  local latest
  latest="$(ls -d "$HOME"/imperator-theme-backup-*/ 2>/dev/null | sort | tail -1 || true)"
  [ -n "$latest" ] && [ -x "${latest}REVERT.sh" ] \
    || die "No backup with REVERT.sh found under ~/imperator-theme-backup-*. Nothing to revert."
  log "Reverting using ${latest}REVERT.sh"
  exec "${latest}REVERT.sh"
}

usage() {
  sed -n '2,14p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
}

# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------
main() {
  local do_deps=1
  for arg in "$@"; do
    case "$arg" in
      --uninstall) uninstall ;;
      --no-deps)   do_deps=0 ;;
      -h|--help)   usage; exit 0 ;;
      *)           die "Unknown argument: $arg (try --help)" ;;
    esac
  done

  require_arch
  log "Imperator theme installer — repo: $REPO"
  [ "$do_deps" -eq 1 ] && install_deps || info "skipping dependency install (--no-deps)"
  capture_backups
  deploy
  apply_live
  checklist
}

main "$@"
