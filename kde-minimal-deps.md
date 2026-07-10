# Dependencias mínimas para el theming de Imperator

Reescrito el 2026-07-09 tras verificar el sistema en vivo. La versión anterior de
este documento (2026-07-06) asumía un bridge KDE Frameworks (`kde-gtk-config`,
`kded6`, `plasma-kactivitymanagerd`, `plasma-integration`) que **ya no está
instalado ni corriendo en este sistema** — confirmado con `pacman -Qi` (paquetes
no encontrados) y `ps aux` (ningún proceso `kded*`/`kde-gtk-config`). El propio
`niri/environment.kdl` documenta por qué en su comentario junto a
`QT_QPA_PLATFORMTHEME`: `plasma-integration` arrastra `plasma-workspace`
completo como dependencia dura en CachyOS — exactamente lo que este entorno
minimalista evita. `qt6ct` es la ruta activa, no un fallback dormido.

## Arquitectura real (sin daemons KDE)

Niri no tiene theming propio para apps GTK/Qt. En este setup ese trabajo lo hace,
en su totalidad, configuración estática desplegada por symlink — **no** un daemon
en segundo plano sincronizando nada en vivo:

- **GTK3/GTK4**: `gtk-theme/` (tema instalado en `~/.local/share/themes/Imperator`)
  + `gtk-config/` (`~/.config/gtk-{3,4}.0`) + la variable `GTK_THEME=Imperator`.
  Autocontenido: no importa ningún paquete de tema externo.
- **Qt6**: `qt6ct/` (`~/.config/qt6ct`) + `QT_QPA_PLATFORMTHEME=qt6ct`.
- **XWayland/X11**: `xsettingsd` propaga los mismos valores vía el protocolo
  XSETTINGS — es el único demonio de fondo real que este pipeline necesita.

## Paquetes imprescindibles

| Paquete | Rol | Nota |
|---|---|---|
| `gtk3`, `gtk4` | Runtime GTK | Ya traen Adwaita compilado (GResource); no se usa como base del tema, Imperator es autocontenido |
| `qt6-base` | Runtime Qt6 | — |
| `qt6ct` | Lee `qt6ct/qt6ct.conf` cuando `QT_QPA_PLATFORMTHEME=qt6ct` | Confirmado instalado y activo |
| `xsettingsd` | Propaga tema/cursor/DPI a clientes XWayland | Lanzado desde `niri/autostart.kdl` |
| `xdg-desktop-portal` + `xdg-desktop-portal-gtk` | File pickers y otros diálogos del portal | Confirmados corriendo; no hay `-kde` compitiendo |
| `char-white` (AUR) | Icon theme base heredado (`Inherits=`) | Provee todo lo que Imperator no recolorea a mano, incluyendo los iconos de carpeta |
| `breeze-icons` | Fallback secundario de iconos (`Inherits=...,breeze-dark,hicolor`) | — |
| `breeze-cursors` (o el paquete de cursor elegido) | Cursor del sistema | Configurado en `xsettingsd.conf`/`settings.ini`, no relacionado con el theming de widgets |
| `breeze` | QStyle de Qt6 (`qt6ct.conf` → `style=breeze`) | Añadido el 2026-07-09: las apps KDE Frameworks 6 (Dolphin, Filelight...) aplican su paleta vía `KColorSchemeManager`, que solo pinta correctamente con un QStyle que sepa leer `kdeglobals` de forma nativa. El hack anterior (`style=Fusion` + paleta custom de `qt6ct` + `imperator.qss`) dejaba toda la ventana en blanco/claro pese a que `kdeglobals` y el entorno estaban correctos — verificado en vivo. **No** es `plasma-integration`: solo el plugin de estilo, sin `plasma-workspace` ni daemons. |
| `gnome-keyring` | Backend de secretos del portal | — |

## Explícitamente NO necesario (y no instalado en este sistema)

| Paquete | Por qué se descartó |
|---|---|
| `plasma-integration` | Arrastra `plasma-workspace` como dependencia dura; su única función (habilitar `QT_QPA_PLATFORMTHEME=kde`) la cubre `qt6ct` sin esa carga |
| `kde-gtk-config`, `kded`/`kded6` | Su función (sincronizar `kdeglobals` → GTK en vivo) no aplica: no hay sesión Plasma cuyo `kdeglobals` sincronizar; el tema GTK se despliega estático por symlink |
| `plasma-kactivitymanagerd` | Servicio de actividades de Plasma Shell; sin Plasma Shell corriendo, no cumple ninguna función |
| `xdg-desktop-portal-kde` | Backend de portal KDE; el backend activo es `xdg-desktop-portal-gtk` |
| `plasma-desktop`, `plasma-workspace`, `kwin`, `plasmashell`, `systemsettings` | Desktop shell completo — Niri reemplaza toda esta capa |
| Kvantum | Sin motor de estilo Qt adicional: `breeze` (ver tabla de imprescindibles) ya cubre el theming nativo de KF6 sin una pieza móvil más |
| `qt5ct` | Sin apps Qt5 activas identificadas en este sistema; `Trolltech.conf` queda como fallback de costo cero para el puñado de apps legacy que puedan leerlo directamente |

## Checklist de verificación (sin daemons que consultar)

```sh
# 1. Las variables de entorno llegan a la sesión
echo $GTK_THEME $QT_QPA_PLATFORMTHEME   # Imperator qt6ct

# 2. Los symlinks de despliegue existen y apuntan al repo
readlink -f ~/.local/share/themes/Imperator
readlink -f ~/.local/share/icons/Imperator
readlink -f ~/.config/qt6ct

# 3. El CSS de GTK parsea sin errores (no requiere GUI)
python3 -c "
import gi; gi.require_version('Gtk','3.0')
from gi.repository import Gtk
p = Gtk.CssProvider()
p.connect('parsing-error', lambda *a: print('ERROR:', a))
p.load_from_path('$HOME/.local/share/themes/Imperator/gtk-3.0/gtk.css')
print('ok')
"

# 4. El portal activo es gtk, no kde
cat /usr/share/xdg-desktop-portal/niri-portals.conf 2>/dev/null || \
  cat /etc/xdg/xdg-desktop-portal/niri-portals.conf 2>/dev/null

# 5. Ningún daemon KDE sobrante corriendo (no debería haber ninguno)
pgrep -a -f "kded|kde-gtk-config|plasma-kactivitymanagerd"   # sin salida
```

Si los 5 checks pasan, el pipeline de theming está completo sin ningún paquete
de la tabla "explícitamente no necesario".
