# Quickshell Configuration

Configuración personal de **Quickshell** para Hyprland.

Proyecto en desarrollo enfocado en personalizar la interfaz del escritorio mediante componentes QML, indicadores del sistema y elementos visuales propios.

## Características

- Barra superior personalizada, con una instancia por cada monitor conectado.
- **Fondo de pantalla animado** con vídeo local en bucle y silenciado (`components/VideoWallpaper.qml`), una superficie por monitor en la capa `background`; usa `~/Imágenes/Wallpapers/Rain_panels_16x9.mp4`.
- Workspaces de Hyprland con animaciones, filtrados por monitor; los overlays (ajustes, lanzador, calendario, notificaciones, portapapeles, energía, dashboard y OSD) se abren en la pantalla activa o en la barra pulsada.
- Tipografía **Departure Mono** en toda la interfaz.
- **Reloj clickeable** con calendario mensual simple (navegación de meses, día actual y selección).
- Indicador de audio integrado con PipeWire.
- Indicador de conexión de red: Wi-Fi y Ethernet.
- Iconografía SVG.
- Tooltips informativos en batería, CPU, red y volumen.
- **Dashboard del sistema** al hacer clic en el icono de CPU (CPU y RAM con sparklines, temperaturas, almacenamiento, actividad de red y aplicaciones en segundo plano con menú contextual estilizado YoRHa: submenús, casillas, radios, iconos y atajos).
- **Sistema de notificaciones**: demonio `org.freedesktop.Notifications`, avisos emergentes (toasts), campana con indicador de no leídas y centro de historial con acciones y descarte.
- OSD de volumen y **OSD de brillo** (backlight en portátiles y monitores externos bajo Hyprland).
- **Escalado automático** según la densidad de la pantalla (`components/Ui.qml`, override con `Ui.manualFactor`).
- **Menú de energía** desde el botón de encendido de la barra: bloquear, suspender, cerrar sesión, reiniciar y apagar (con confirmación en acciones destructivas y navegación por teclado).
- **Panel de ajustes rápidos** con secciones separadas:
  - Clic en **audio** → Audio (volumen y micrófono con selector de salida).
  - Clic en **red** → Red + Bluetooth (lista Wi-Fi con conexión/contraseña, adaptador y dispositivos emparejados).
  - Clic en **batería** → Sistema (tarjeta de batería destacada, brillo, perfil de energía, bloqueo y menú de energía).
  - El interruptor **No molestar** está en el centro de notificaciones (campana).
  - `SUPER + A` o `qs ipc call quicksettings toggle` → panel completo con todas las secciones (`toggleAudio`, `toggleRed`, `toggleSistema` por IPC para abrir una sola).
- **App Launcher integrado** con rejilla de iconos y búsqueda (se abre con `SUPER + R` o `qs ipc call launcher toggle`).
- **Historial del portapapeles** con `cliphist` + `wl-clipboard`, overlay propio YoRHa con búsqueda, navegación, copiado y borrado (se abre con `SUPER + SHIFT + V` o `qs ipc call clipboard toggle`).
- **Capturas de pantalla** con `grim` + `slurp` + `swappy`, selección con colores YoRHa, editor `swappy` tematizado y notificación al guardar:
  - `Print`: seleccionar región con `slurp` y editar en `swappy`.
  - `SUPER + Print`: captura de pantalla completa.
  - `SUPER + SHIFT + Print`: captura de la ventana activa.

## Estructura

```text
quickshell/
├── assets/
│   ├── fonts/
│   │   ├── DepartureMono-Regular.otf
│   │   └── LICENSE
│   └── icons/
│       ├── battery-*.svg
│       ├── bell.svg
│       ├── bell-dot.svg
│       ├── brightness.svg
│       ├── cpu.svg
│       ├── ethernet-port.svg
│       ├── memory-stick.svg
│       ├── monitor-activity.svg
│       ├── search.svg
│       ├── volume-*.svg
│       └── wifi-*.svg
├── components/
│   ├── Audio.qml
│   ├── Clock.qml
│   ├── NetworkStatus.qml
│   ├── NotificationService.qml
│   ├── StatusIcon.qml
│   ├── Sparkline.qml
│   ├── TrayMenu.qml
│   ├── TrayMenuPanel.qml
│   ├── TraySubmenu.qml
│   ├── Cpu.qml
│   ├── Ui.qml
│   ├── qmldir
│   ├── Workspace.qml
│   ├── AppLauncher.qml
│   ├── AppLauncher.md
│   ├── VideoWallpaper.qml
│   ├── QuickSlider.qml
│   └── QuickToggle.qml
├── modules/
│   ├── VolumeOSD.qml
│   ├── BrightnessOSD.qml
│   ├── CalendarPopup.qml
│   ├── ClipboardPopup.qml
│   ├── NotificationCenter.qml
│   ├── NotificationToasts.qml
│   ├── PowerMenu.qml
│   ├── QuickSettingsPanel.qml
│   └── SystemDashboard.qml
├── scripts/
│   ├── brightness-step
│   ├── install.sh
│   └── screenshot
├── extras/
│   ├── cliphist/
│   ├── fontconfig/fonts.conf
│   ├── swappy/
│   ├── themes/YoRHa-dark/
│   ├── hyprland-binds.conf
│   └── hyprland-binds.lua
├── deps.txt
├── shell.qml
├── Pendientes.md
├── README.md
└── .gitignore
```

## Software externo

- `cliphist` + `wl-clipboard`: historial del portapapeles (servicio de usuario `cliphist.service` con watchers de texto e imagen). Configuración en `~/.config/cliphist/config`.
- `grim`, `slurp`, `swappy`: capturas y edición. Configuración de `swappy` en `~/.config/swappy/config` (`~/Imágenes/Screenshots`) y tema GTK `YoRHa-dark` en `~/.themes/YoRHa-dark` para el editor.
- Iconos: tema `Tulasi.Noir` (monocromo, pixel art en SVG; <https://github.com/ShringarStudio/Tulasi.Noir>, licencia CC BY-NC-SA 4.0) instalado en `~/.local/share/icons/Tulasi.Noir` y seleccionado en GTK, `gsettings` y `xsettingsd`. Hereda de `Papirus-Dark` (`papirus-icon-theme`), `breeze-dark`, `Adwaita` e `hicolor` como respaldo para apps sin icono propio; los iconos que ya vienen incluidos en la app o en la bandeja (pixmaps) no dependen del tema.
- `QT_QPA_PLATFORMTHEME=gtk3` en Hyprland para que las apps Qt (y Quickshell) resuelvan los iconos del tema GTK.
- Atajos en `~/.config/hypr/hyprland.lua`: `Print`, `SUPER + Print`, `SUPER + SHIFT + Print` (capturas) y `SUPER + SHIFT + V` (portapapeles).

## Instalación

Clona el repositorio en la ubicación de configuración de Quickshell y ejecuta el instalador:

```bash
git clone https://github.com/TurronMantecoso/Proyecto-Quickshell.git ~/.config/quickshell
~/.config/quickshell/scripts/install.sh --start
```

Si prefieres clonarlo en otra ruta (por ejemplo `~/dotfiles/quickshell`), enlázalo con `--link`:

```bash
git clone https://github.com/TurronMantecoso/Proyecto-Quickshell.git ~/dotfiles/quickshell
~/dotfiles/quickshell/scripts/install.sh --link --start
```

El instalador (Arch Linux + Hyprland):

- Instala las dependencias de `deps.txt` con `pacman -S --needed` (núcleo y opcionales).
- Instala la fuente `Departure Mono` (`assets/fonts/DepartureMono-Regular.otf`) en `~/.local/share/fonts/DepartureMono/` y la configura como tipografía predeterminada de todo el sistema mediante `~/.config/fontconfig/fonts.conf`, `gsettings`, GTK 3/4 y `xsettingsd` (con fallback automático para emoji e iconos).
- Instala el tema de iconos `Tulasi.Noir` en `~/.local/share/icons/Tulasi.Noir` (desde `assets/icons/Tulasi.Noir` si existe o clonando su repositorio) y lo selecciona en `gsettings`, GTK 3/4 y `xsettingsd`, con `Papirus-Dark` como respaldo. Corrige además el `index.theme` local de `hicolor` si está incompleto.
- Da permisos de ejecución a `scripts/*`.
- Copia las configuraciones de `extras/` que falten (cliphist, swappy, tema `YoRHa-dark`), sin sobrescribir las existentes.
- Habilita/inicia `bluetooth.service`, `NetworkManager.service`, `power-profiles-daemon.service` y `cliphist.service`.
- Añade los atajos de Hyprland (lanzador, portapapeles, capturas y panel de ajustes), `QT_QPA_PLATFORMTHEME=gtk3` y el autostart `brightness-step restore` (para conservar el brillo de monitores externos) a `~/.config/hypr/hyprland.lua` o `hyprland.conf`, de forma idempotente y sin duplicar si ya existen.
- Arranca Quickshell con `--start` (o `--restart` si ya estaba corriendo).

Opciones útiles:

```bash
scripts/install.sh --dry-run        # ver qué haría sin cambiar nada
scripts/install.sh --no-deps        # omitir pacman
scripts/install.sh --no-optional    # no instalar dependencias opcionales
scripts/install.sh --no-extras      # no copiar extras/
scripts/install.sh --no-services    # no tocar servicios
scripts/install.sh --no-binds       # no tocar atajos/ajustes de Hyprland
scripts/install.sh --help
```

Requisitos: Arch Linux (u otra distro con esos paquetes instalados a mano), Hyprland con `qs` en el PATH y una sesión Wayland. Para que se vean los iconos de aplicaciones y de la bandeja se usa el tema `Tulasi.Noir` (licencia CC BY-NC-SA 4.0, atribución a Shringar Studio) con `papirus-icon-theme` como respaldo, y Qt con `QT_QPA_PLATFORMTHEME=gtk3` (plugin incluido en `qt6-base`); el instalador selecciona `Tulasi.Noir` en GTK/gsettings. Tras añadir los atajos, recarga Hyprland (`hyprctl reload`) o reinicia sesión.

---

*Proyecto personal en desarrollo.*
