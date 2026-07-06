# KDE mínimo para el theming de Imperator (sin Plasma completo)

Evidencia recolectada en vivo el 2026-07-06 sobre el sistema actual (que ya tiene
Plasma completo instalado). El objetivo: la próxima vez que se reinstale el
sistema, saber exactamente qué paquetes KDE son necesarios para que el bridge
de theming GTK/Qt siga funcionando bajo Niri, sin volver a tirar
`plasma-desktop`/`plasma-workspace` completos.

## Por qué existen piezas de KDE en un setup de Niri

Niri no tiene theming propio para apps GTK/Qt. Ese trabajo lo hacen tres
demonios de KDE Frameworks corriendo en segundo plano, sin KWin ni Plasma
Shell activos.

## Tier 1 — Imprescindibles (confirmado con evidencia, sin esto se rompe el theming)

| Paquete | Rol confirmado | Evidencia |
|---|---|---|
| `plasma-integration` | Provee `KDEPlasmaPlatformTheme6.so`, el plugin que hace funcionar `QT_QPA_PLATFORMTHEME=kde` (seteado en `niri/environment.kdl:22`) | `pacman -Ql plasma-integration \| grep platformtheme` |
| `kde-gtk-config` | Instala el módulo `gtkconfig` de kded6, que sincroniza `kdeglobals` → GTK3/4 en vivo | Módulo confirmado cargado vía `qdbus6 org.kde.kded6 /kded loadedModules` → `gtkconfig` |
| `kded6` (paquete `kded`) | Demonio que hospeda el módulo `gtkconfig` de arriba | `systemctl --user` lo muestra `running`; es dependencia dura de `kde-gtk-config` |
| `plasma-kactivitymanagerd` | Servicio corriendo que KF6 (kio/kservice) espera encontrar | Confirmado `running` en `systemctl --user list-units` |
| `xsettingsd` | Propaga fuente/cursor/GTK settings a apps XWayland vía protocolo XSETTINGS | Proceso confirmado corriendo (`pgrep xsettingsd`); config en `~/.config/xsettingsd/xsettingsd.conf` |

## Tier 2 — Se instalan solas, no pelees contra ellas

| Paquete | Por qué aparece igual |
|---|---|
| `xdg-desktop-portal-kde` | Dependencia dura de `plasma-integration` (`pacman -Qi plasma-integration` lo lista en `Depends On`). **Nunca se activa como backend** (confirmado: 0 entradas en journal, `niri-portals.conf` solo prefiere `gnome;gtk`). Se queda instalado pero inerte — no intentes removerlo, pacman lo vuelve a pedir. |
| `breeze-icons`, `kcolorscheme`, `kconfig`, `kcoreaddons`, etc. (KF6 base) | Dependencias transitivas de los paquetes de Tier 1. Pacman las resuelve solo. |

## Tier 3 — Portales/backends realmente activos (no son "KDE")

Estos ya los tienes documentados en el repo, se listan aquí solo para cerrar el mapa:

- `xdg-desktop-portal` + `xdg-desktop-portal-gtk` — backend real de portales (confirmado `running`), define file pickers.
- Backend de secretos: `gnome-keyring` (declarado en `niri-portals.conf`: `org.freedesktop.impl.portal.Secret=gnome-keyring`), **no** kwallet.

## Lo que NO hace falta instalar

Confirmado por ausencia total de referencias en `niri/*.kdl`, scripts de autostart, waybar y fuzzel:

- `plasma-desktop`, `plasma-workspace`, `kwin`, `plasmashell`, `systemsettings`, `krunner`, `kglobalaccel` (niri maneja sus propios binds), `kaccess`, `ksplash`, `powerdevil`, `kscreen`
- Apps de `kde-applications`: `dolphin`, `okular`, `gwenview`, `ark`, `filelight`, `kcalc`, `kwalletmanager`, `partitionmanager`, `isoimagewriter`, `kinfocenter`, `milou`, `kmenuedit`
- `spectacle` — las capturas de pantalla usan la acción nativa de niri (`screenshot`/`screenshot-screen`/`screenshot-window`, ver `binds.kdl:111-114`) + `satty` para anotar, no spectacle

Excepción deliberada, no theming: `kdeconnect` (proceso `kdeconnectd` confirmado corriendo) y `konsole` sí se usan como apps normales — instálalos porque los usas, no porque el theming los necesite.

## qt6ct — instalado pero dormido

`qt6ct` está instalado y `theme/qt6ct/` tiene su config, pero con
`QT_QPA_PLATFORMTHEME=kde` activo, qt6ct no es el que aplica el tema — es un
fallback en reserva. No es necesario instalarlo para que nada se rompa; solo
tenlo a mano si algún día cambias esa variable de entorno.

## Instalación mínima recomendada

```sh
sudo pacman -S plasma-integration kde-gtk-config kactivitymanagerd xsettingsd \
               xdg-desktop-portal xdg-desktop-portal-gtk gnome-keyring
```

`xdg-desktop-portal-kde` y el resto de dependencias KF6 llegan solas por
`plasma-integration`/`kde-gtk-config`. No agregues `plasma-desktop` ni
`plasma-workspace` al comando de arriba.

## Checklist post-instalación (verificar que nada se rompió)

```sh
# 1. El módulo gtkconfig debe estar cargado en kded6
qdbus6 org.kde.kded6 /kded org.kde.kded6.loadedModules | grep gtkconfig

# 2. xsettingsd debe estar corriendo
pgrep -a xsettingsd

# 3. kactivitymanagerd debe estar activo
systemctl --user is-active plasma-kactivitymanagerd

# 4. La variable de entorno Qt debe llegar a las apps
echo $QT_QPA_PLATFORMTHEME   # debe imprimir "kde"

# 5. El portal preferido sigue apuntando a gtk, no a kde
cat /usr/share/xdg-desktop-portal/niri-portals.conf
```

Si los 5 checks pasan, el bridge de theming está completo sin haber tocado
`plasma-desktop`.
