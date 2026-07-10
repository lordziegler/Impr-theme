# Dependencias mínimas para el theming de Imperator

Reescrito el 2026-07-09 (segunda vez, mismo día) tras un ciclo completo de
verificación en vivo. La primera reescritura de hoy asumía que `qt6ct` solo
(sin `plasma-integration`) bastaba para themear todo Qt6, incluyendo Dolphin.
**Falso, verificado en vivo**: `qt6ct` themea correctamente su propia ventana
y apps Qt6 no-KF6 (confirmado con CopyQ), pero las apps KDE Frameworks 6
(Dolphin, Filelight...) leen `kdeglobals` vía `KColorSchemeManager`, un
mecanismo que solo pinta correctamente bajo el `QPlatformTheme` real de KDE
— no bajo `qt6ct`, sin importar `style=`/`custom_palette=`. Confirmado
externamente: es un problema documentado de `qt6ct` vainilla con apps KF6
fuera de una sesión Plasma (ver hilos de Arch Forums / el paquete
`qt6ct-kde`, que existe específicamente para parchear este gap).

La solución no fue una AUR de terceros sino corregir una asunción falsa:
`plasma-integration` **no** arrastra `plasma-workspace` en la versión
empaquetada actual (6.7.2-1.1) — son 143 KiB, sin `kwin`/`plasmashell`.
Esa era la razón original (2026-07-06/07) para excluirlo, y ya no aplica.
`QT_QPA_PLATFORMTHEME` es ahora `kde`, no `qt6ct`.

## Arquitectura real (sin shell de escritorio KDE)

Niri no tiene theming propio para apps GTK/Qt. Sigue sin haber un daemon en
segundo plano sincronizando nada en vivo — la diferencia con la versión
anterior de este documento es solo qué *plugin de plataforma* Qt6 usa:

- **GTK3/GTK4**: `gtk-theme/` (tema instalado en `~/.local/share/themes/Imperator`)
  + `gtk-config/` (`~/.config/gtk-{3,4}.0`) + la variable `GTK_THEME=Imperator`.
  Autocontenido: no importa ningún paquete de tema externo.
- **Qt6**: `plasma-integration` provee el plugin `KDEPlasmaPlatformTheme6.so`,
  activado vía `QT_QPA_PLATFORMTHEME=kde`. Lee `kdeglobals`
  (`~/.config/kdeglobals`, symlink-adjacent vía `[General] ColorScheme=`
  apuntando a `~/.local/share/color-schemes/ImperatorDark.colors`) para
  paleta, y `[Icons] Theme=Imperator` para iconos. `qt6ct/` se mantiene como
  fallback dormido (ver abajo) para el caso de que `QT_QPA_PLATFORMTHEME`
  vuelva a cambiar.
- **XWayland/X11**: `xsettingsd` propaga los mismos valores vía el protocolo
  XSETTINGS — es el único demonio de fondo real que este pipeline necesita.

## Paquetes imprescindibles

| Paquete | Rol | Nota |
|---|---|---|
| `gtk3`, `gtk4` | Runtime GTK | Ya traen Adwaita compilado (GResource); no se usa como base del tema, Imperator es autocontenido |
| `qt6-base` | Runtime Qt6 | — |
| `plasma-integration` | Plugin `QT_QPA_PLATFORMTHEME=kde`; aplica `kdeglobals` (paleta + iconos) a toda app Qt6, no solo KF6 | Añadido el 2026-07-09 (segunda vuelta): es la única vía verificada que themea Dolphin/Filelight correctamente. 143 KiB, sin `plasma-workspace`/`kwin`/`plasmashell`. Trae `xdg-desktop-portal-kde` como dependencia dura (ver nota abajo) |
| `xsettingsd` | Propaga tema/cursor/DPI a clientes XWayland | Lanzado desde `niri/autostart.kdl` |
| `xdg-desktop-portal` + `xdg-desktop-portal-gtk` | File pickers y otros diálogos del portal | Backend activo confirmado por `niri-portals.conf`; `xdg-desktop-portal-kde` ahora también está instalado (dependencia de `plasma-integration`) pero no es el backend preferido para ninguna interfaz — coexisten, se resuelven por interfaz, no por instalación |
| `char-white` (AUR) | Icon theme base heredado (`Inherits=`) | Provee todo lo que Imperator no recolorea a mano, incluyendo los iconos de carpeta |
| `breeze-icons` | Fallback secundario de iconos (`Inherits=...,breeze-dark,hicolor`) | — |
| `breeze-cursors` (o el paquete de cursor elegido) | Cursor del sistema | Configurado en `xsettingsd.conf`/`settings.ini`, no relacionado con el theming de widgets |
| `breeze` | QStyle de Qt6 | Sigue instalado desde el intento con `qt6ct`; `plasma-integration` también lo usa como estilo por defecto para pintar los widgets con la paleta de `kdeglobals` |
| `gnome-keyring` | Backend de secretos del portal | — |

## Explícitamente NO necesario (y no instalado en este sistema)

| Paquete | Por qué se descartó |
|---|---|
| `kde-gtk-config`, `kded`/`kded6` | Su función (sincronizar `kdeglobals` → GTK en vivo) no aplica: no hay sesión Plasma cuyo `kdeglobals` sincronizar; el tema GTK se despliega estático por symlink |
| `plasma-kactivitymanagerd` | Servicio de actividades de Plasma Shell; sin Plasma Shell corriendo, no cumple ninguna función |
| `plasma-desktop`, `plasma-workspace`, `kwin`, `plasmashell`, `systemsettings` | Desktop shell completo — Niri reemplaza toda esta capa. **No** son dependencias de `plasma-integration`, confirmado con `pacman -Si` |
| Kvantum | Sin motor de estilo Qt adicional: `breeze` (vía `plasma-integration`) ya cubre el theming nativo de KF6 sin una pieza móvil más |
| `qt5ct` | Sin apps Qt5 activas identificadas en este sistema; `Trolltech.conf` queda como fallback de costo cero para el puñado de apps legacy que puedan leerlo directamente |
| `qt6ct-kde` (AUR) | Alternativa descartada por decisión explícita de evitar paquetes AUR de terceros para esto — `plasma-integration` (oficial, en repos) resuelve el mismo problema sin ese costo |

## Checklist de verificación (sin daemons que consultar)

```sh
# 1. Las variables de entorno llegan a la sesión
echo $GTK_THEME $QT_QPA_PLATFORMTHEME   # Imperator kde

# 2. El plugin de plataforma correcto está instalado
find /usr/lib/qt6/plugins/platformthemes -iname '*kde*'   # KDEPlasmaPlatformTheme6.so

# 3. Un proceso Qt6 real (no qt6ct) carga ese plugin, no libqt6ct.so
PID=$(pgrep -x dolphin | head -1)
grep -o '/usr/lib/qt6/plugins/platformthemes/[^ ]*\.so' /proc/$PID/maps

# 4. Los symlinks de despliegue existen y apuntan al repo
readlink -f ~/.local/share/themes/Imperator
readlink -f ~/.local/share/icons/Imperator
readlink -f ~/.local/share/color-schemes/ImperatorDark.colors

# 5. kdeglobals tiene el color scheme e iconos correctos
kreadconfig6 --file kdeglobals --group General --key ColorScheme   # ImperatorDark
kreadconfig6 --file kdeglobals --group Icons --key Theme           # Imperator

# 6. El CSS de GTK parsea sin errores (no requiere GUI)
python3 -c "
import gi; gi.require_version('Gtk','3.0')
from gi.repository import Gtk
p = Gtk.CssProvider()
p.connect('parsing-error', lambda *a: print('ERROR:', a))
p.load_from_path('$HOME/.local/share/themes/Imperator/gtk-3.0/gtk.css')
print('ok')
"

# 7. Ningún daemon KDE de shell corriendo (no debería haber ninguno)
pgrep -a -f "kwin|plasmashell|plasma-kactivitymanagerd"   # sin salida
```

Si los 7 checks pasan, el pipeline de theming está completo sin ningún paquete
de la tabla "explícitamente no necesario".
