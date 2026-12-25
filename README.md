# Quickshell Configuration

Configuración personal de **Quickshell** para Hyprland.

Proyecto en desarrollo enfocado en personalizar la interfaz del escritorio mediante componentes QML, indicadores del sistema y elementos visuales propios.

## Características

- Barra superior personalizada, con una instancia por cada monitor conectado.
- **Fondo de pantalla gestionado por `waypaper`**: imágenes con `awww` y vídeos con `mpvpaper`, aplicados a todas las pantallas. El shell no dibuja su propio fondo; `waypaper` sigue siendo la fuente de verdad y el shell incluye un **selector nativo** con estética YoRHa (`SUPER + W` o `qs ipc call wallpaper toggle`): búsqueda, filtros TODO/IMÁGENES/VÍDEOS, miniaturas y cambio automático de backend al aplicar. Lee el estado con `scripts/wallpaper-status`, enumera la carpeta con `scripts/wallpaper-list`, aplica con `scripts/wallpaper-set` (`monitors = All`) y permite restaurar o abrir la ventana GTK de waypaper desde Ajustes rápidos o IPC.
- **Panel multimedia MPRIS**: cuando hay algún reproductor aparece una barra fina clicable en el borde inferior central de la barra superior (con el progreso de la pista); al pulsarla (solo clic) emerge del borde superior centrado una tarjeta ancha YoRHa, sin icono en la barra del sistema. Muestra portada o marcador `SIN CARÁTULA`, título, artista, álbum, progreso con tiempos y búsqueda por clic/arrastre, controles de aleatorio/anterior/reproducción/pausa/siguiente/bucle según soporte MPRIS y la lista de reproductores activos (la elección solo vive en memoria de sesión). Se cierra con `Esc` o clic fuera, no se abre ni permanece visible si hay una ventana a pantalla completa y admite `qs ipc call media toggle`.
- Workspaces de Hyprland con animaciones, filtrados por monitor; los overlays (ajustes, lanzador, calendario, notificaciones, portapapeles, energía, dashboard, multimedia y OSD) se abren en la pantalla activa o en la barra pulsada.
- Tipografía **Departure Mono** en toda la interfaz.
- **Reloj clickeable** con calendario mensual simple (navegación de meses, día actual y selección).
- Indicador de audio integrado con PipeWire.
- Indicador de conexión de red: Wi-Fi y Ethernet.
- Iconografía SVG.
- Tooltips informativos en batería, CPU, red y volumen.
- **Barra minimalista**: la bandeja del sistema no ocupa espacio fijo; un indicador discreto a la derecha (visible solo si hay aplicaciones en segundo plano) abre bajo demanda un desplegable con hover o clic. Dentro se muestran los iconos, sus tooltips y los menús contextuales estilizados YoRHa (`TrayMenu`/`TraySubmenu`); se cierra al salir el puntero, con clic fuera o `Escape`.
- **Dashboard del sistema** al hacer clic en el icono de CPU (CPU y RAM con sparklines, temperaturas, almacenamiento y actividad de red).
- **Sistema de notificaciones**: demonio `org.freedesktop.Notifications`, avisos emergentes (toasts), campana con indicador de no leídas y centro de historial con acciones y descarte.
- OSD de volumen, **OSD de brillo** (backlight en portátiles y monitores externos bajo Hyprland) y **OSD de bloqueos de teclado** (Bloq Mayús / Bloq Num, a partir de los LEDs de bloqueo del kernel; si el teclado no expone esos LEDs el aviso no se muestra).
- **Escalado automático** según la densidad de la pantalla (`components/Ui.qml`, override con `Ui.manualFactor`).
- **Paleta YoRHa fija** centralizada en `components/Theme.qml`; no se genera dinámicamente ni depende del wallpaper.
- **Sesión**: `hyprlock` para la pantalla de bloqueo YoRHa y `hypridle` para la inactividad (apagar pantalla a los 4 min, bloquear a los 5 min y suspender a los 30 min). El menú de energía, ajustes rápidos, `SUPER + L` e `hypridle` usan `scripts/lock-session` para evitar instancias duplicadas de `hyprlock`.
- **Menú de energía** desde el botón de encendido de la barra: bloquear, suspender, cerrar sesión, reiniciar y apagar (con confirmación en acciones destructivas y navegación por teclado).
- **Panel de ajustes rápidos** con secciones separadas:
  - Clic en **audio** → Audio (volumen y micrófono con selector de salida).
  - Clic en **red** → Red + Bluetooth (lista Wi-Fi con conexión/contraseña, adaptador y dispositivos emparejados).
  - Clic en **batería** → Sistema (tarjeta de batería destacada, brillo, perfil de energía, bloqueo y menú de energía).
  - El interruptor **No molestar** está en el centro de notificaciones (campana).
  - `SUPER + A` o `qs ipc call quicksettings toggle` → panel completo con todas las secciones (`toggleAudio`, `toggleRed`, `toggleSistema` por IPC para abrir una sola).
- **App Launcher integrado** con rejilla de iconos y búsqueda (se abre con `SUPER + R` o `qs ipc call launcher toggle`).
- **Historial del portapapeles** con `cliphist` + `wl-clipboard`, overlay propio YoRHa con búsqueda, navegación, copiado y borrado (se abre con `SUPER + SHIFT + V` o `qs ipc call clipboard toggle`).
- **Capturas de pantalla** con `grimblast` (sobre `grim` + `slurp` + `wl-clipboard`): cada captura se copia de inmediato al portapapeles, con selección en colores YoRHa y aviso de notificación:
  - `Print`: seleccionar región o ventana con `slurp` y copiarla al portapapeles.
  - `SUPER + Print`: captura de pantalla completa copiada al portapapeles.
  - `SUPER + SHIFT + Print`: captura de la ventana activa copiada al portapapeles.

## Control por IPC

Los overlays se pueden abrir, cerrar o alternar desde la terminal:

```bash
qs ipc call launcher toggle
qs ipc call quicksettings toggle        # también toggleAudio, toggleRed, toggleSistema
qs ipc call clipboard toggle
qs ipc call tray toggle
qs ipc call dashboard toggle
qs ipc call calendar toggle
qs ipc call notifications toggle
qs ipc call power toggle
qs ipc call media toggle               # abre/cierra el panel multimedia
qs ipc call media open                 # abre el panel multimedia
qs ipc call media close                # cierra el panel multimedia
qs ipc call wallpaper toggle            # abre/cierra el selector nativo de fondos
qs ipc call wallpaper open              # abre el selector nativo de fondos
qs ipc call wallpaper close             # cierra el selector nativo
qs ipc call wallpaper refresh           # relee el estado de waypaper
qs ipc call wallpaper external          # abre waypaper (ventana GTK)
qs ipc call wallpaper restore           # restaura el último wallpaper
```

Los paneles admiten además `open` y `close`; `wallpaper` expone `open`, `toggle`, `close`, `external`, `restore` y `refresh`.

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
│   ├── TrayDropdown.qml
│   ├── TrayMenu.qml
│   ├── TrayMenuPanel.qml
│   ├── TraySubmenu.qml
│   ├── Cpu.qml
│   ├── Theme.qml
│   ├── Ui.qml
│   ├── qmldir
│   ├── Workspace.qml
│   ├── AppLauncher.qml
│   ├── AppLauncher.md
│   ├── QuickSlider.qml
│   └── QuickToggle.qml
├── modules/
│   ├── VolumeOSD.qml
│   ├── BrightnessOSD.qml
│   ├── KeyboardOSD.qml
│   ├── MediaPanel.qml
│   ├── CalendarPopup.qml
│   ├── ClipboardPopup.qml
│   ├── NotificationCenter.qml
│   ├── NotificationToasts.qml
│   ├── PowerMenu.qml
│   ├── QuickSettingsPanel.qml
│   ├── SystemDashboard.qml
│   └── WallpaperSelector.qml
├── scripts/
│   ├── brightness-step
│   ├── install.sh
│   ├── lock-session
│   ├── screenshot
│   ├── wallpaper-backend
│   ├── wallpaper-list
│   ├── wallpaper-post
│   ├── wallpaper-restore
│   ├── wallpaper-set
│   ├── wallpaper-status
│   └── waypaper-open
├── extras/
│   ├── cliphist/
│   ├── fontconfig/fonts.conf
│   ├── hypridle/hypridle.conf
│   ├── hyprlock/hyprlock.conf
│   ├── themes/YoRHa-dark/
│   ├── waypaper/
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
- `grimblast` (`grimblast-git`, AUR) + `grim`, `slurp`, `hyprpicker`, `jq` y `wl-clipboard`: capturas que se copian de inmediato al portapapeles (`Print`, `SUPER + Print`, `SUPER + SHIFT + Print`). El instalador instala `grimblast-git` con `paru`/`yay` si no está disponible en los repos oficiales.
- Iconos: tema `Tulasi.Noir` (monocromo, pixel art en SVG; <https://github.com/ShringarStudio/Tulasi.Noir>, licencia CC BY-NC-SA 4.0) instalado en `~/.local/share/icons/Tulasi.Noir` y seleccionado en GTK, `gsettings` y `xsettingsd`. Hereda de `Papirus-Dark` (`papirus-icon-theme`), `breeze-dark`, `Adwaita` e `hicolor` como respaldo para apps sin icono propio; los iconos que ya vienen incluidos en la app o en la bandeja (pixmaps) no dependen del tema.
- `waypaper` + `awww`/`mpvpaper`: fuente de verdad del fondo. Configuración en `~/.config/waypaper/config.ini` (el instalador no la sobrescribe; si `use_xdg_state` está activo, el estado vive en `~/.local/state/waypaper/state.ini`). `awww` aplica imágenes y `mpvpaper` vídeos; el backend es global y el selector aplica siempre el mismo fondo a todas las pantallas (`monitors = All`). El shell lee el estado con `scripts/wallpaper-status` (directamente de `config.ini`/`state.ini`, sin efectos secundarios) y `scripts/wallpaper-restore` restaura al iniciar (para vídeo usa `--no-post-command`, evitando que `awww` vuelva a levantarse).
- **Selector nativo de fondos**: `SUPER + W` o `qs ipc call wallpaper toggle` abre el overlay YoRHa (`modules/WallpaperSelector.qml`) en la pantalla activa. `scripts/wallpaper-list` enumera la carpeta de waypaper respetando `subfolders`, `all_subfolders`, `show_hidden`, `show_gifs_only` y `sort`; reutiliza las miniaturas de la caché de waypaper y genera las de vídeos nuevos con `ffmpegthumbnailer` o `ffmpeg` si están disponibles. `scripts/wallpaper-set <ruta>` valida el tipo, actualiza `backend`, `monitors = All` y `wallpaper` en `config.ini`/`state.ini`, elige `awww` o `mpvpaper` automáticamente y aplica con `scripts/wallpaper-restore`. `F5` o `RECARGAR` refresca la lista tras añadir archivos. La tarjeta `FONDO // WAYPAPER` de Ajustes rápidos muestra el estado y abre este selector.
- **Ventana GTK de waypaper (alternativa)**: `qs ipc call wallpaper external` o el comando `waypaper` abren la interfaz GTK. El instalador enlaza `scripts/waypaper-open` como `~/.local/bin/waypaper`: al abrir la ventana fuerza temporalmente el backend `mpvpaper` para mostrar imágenes y vídeos juntos, y al cerrar deja el backend acorde al tipo de fondo actual (`awww` o `mpvpaper`). Con argumentos (`waypaper --restore`, `--list`, ...) el lanzador no cambia nada. El `post_command` recomendado es `scripts/wallpaper-post`: para imágenes delega en `set-wallpaper.sh` (paleta de otras apps) y para vídeos limpia `awww`/`swww` sin ejecutar `matugen`. Para cambiar de vídeo con `mpvpaper` en marcha hace falta `socat`.
- `QT_QPA_PLATFORMTHEME=gtk3` en Hyprland para que las apps Qt (y Quickshell) resuelvan los iconos del tema GTK.
- `hyprlock` + `hypridle`: configuración en `~/.config/hypr/hyprlock.conf` y `~/.config/hypr/hypridle.conf` (paleta YoRHa fija, sin persistencia del shell). `hypridle` se inicia con Hyprland y `SUPER + L` bloquea la sesión.
- Si una instancia de `hyprlock` se cierra de forma anómala y Hyprland queda en la pantalla de error (`lockdead`), se recupera con `hyprctl eval 'return hl.clear_crashed_lockscreen()'`; el comando se niega si hay un bloqueo real activo.
- Si al cambiar entre imagen y vídeo queda un fondo residual, `scripts/wallpaper-restore` limpia el backend inactivo. Al cambiar desde la ventana GTK de waypaper, usá `scripts/wallpaper-post` como `post_command` para que también se limpien `awww`/`mpvpaper` según el tipo de archivo.
- Atajos en `~/.config/hypr/hyprland.lua`: `SUPER + L` (bloquear sesión), `SUPER + R` (lanzador), `SUPER + A` (ajustes rápidos), `SUPER + W` (selector nativo de fondos), `Print`, `SUPER + Print`, `SUPER + SHIFT + Print` (capturas) y `SUPER + SHIFT + V` (portapapeles).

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

- Instala las dependencias de `deps.txt`: primero las de núcleo (obligatorias) y después las opcionales una a una, con `pacman` y fallback a `paru`/`yay` si alguna solo está en AUR (como `grimblast-git`).
- Instala la fuente `Departure Mono` (`assets/fonts/DepartureMono-Regular.otf`) en `~/.local/share/fonts/DepartureMono/` y la configura como tipografía predeterminada de todo el sistema mediante `~/.config/fontconfig/fonts.conf`, `gsettings`, GTK 3/4 y `xsettingsd` (con fallback automático para emoji e iconos).
- Instala el tema de iconos `Tulasi.Noir` en `~/.local/share/icons/Tulasi.Noir` (desde `assets/icons/Tulasi.Noir` si existe o clonando su repositorio) y lo selecciona en `gsettings`, GTK 3/4 y `xsettingsd`, con `Papirus-Dark` como respaldo. Corrige además el `index.theme` local de `hicolor` si está incompleto.
- Da permisos de ejecución a `scripts/*`.
- Copia las configuraciones de `extras/` que falten (cliphist, hyprlock, hypridle, tema `YoRHa-dark`), sin sobrescribir las existentes.
- Habilita/inicia `bluetooth.service`, `NetworkManager.service`, `power-profiles-daemon.service` y `cliphist.service`.
- Añade los atajos de Hyprland (bloqueo de sesión, lanzador, portapapeles, capturas, panel de ajustes y selector de fondos), los autostarts de `hypridle` y `wallpaper-restore`, `QT_QPA_PLATFORMTHEME=gtk3` y el autostart `brightness-step restore` (para conservar el brillo de monitores externos) a `~/.config/hypr/hyprland.lua` o `hyprland.conf`. El bloque gestionado se actualiza en el sitio entre sus marcadores (con respaldo previo) y no toca nada fuera de él.
- Enlaza `scripts/waypaper-open` como `~/.local/bin/waypaper` para que el comando `waypaper` abra la ventana GTK con cambio automático de backend (el selector nativo no depende de este enlace).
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
