# Quickshell Configuration

Configuración personal de **Quickshell** para Hyprland.

Proyecto en desarrollo enfocado en personalizar la interfaz del escritorio mediante componentes QML, indicadores del sistema y elementos visuales propios.

## Características

- Barra superior personalizada.
- Workspaces de Hyprland con animaciones.
- **Reloj clickeable** con calendario mensual simple (navegación de meses, día actual y selección).
- Indicador de audio integrado con PipeWire.
- Indicador de conexión de red: Wi-Fi y Ethernet.
- Iconografía SVG.
- Tooltips informativos en batería, CPU, red y volumen.
- **Dashboard del sistema** al hacer clic en el icono de CPU (CPU y RAM con sparklines, temperaturas, almacenamiento, actividad de red y aplicaciones en segundo plano con menú contextual estilizado YoRHa: submenús, casillas, radios, iconos y atajos).
- **Sistema de notificaciones**: demonio `org.freedesktop.Notifications`, avisos emergentes (toasts), campana con indicador de no leídas y centro de historial con acciones y descarte.
- OSD de volumen y **OSD de brillo**.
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
│   └── screenshot
├── shell.qml
├── Pendientes.md
├── README.md
└── .gitignore
```

## Software externo

- `cliphist` + `wl-clipboard`: historial del portapapeles (servicio de usuario `cliphist.service` con watchers de texto e imagen). Configuración en `~/.config/cliphist/config`.
- `grim`, `slurp`, `swappy`: capturas y edición. Configuración de `swappy` en `~/.config/swappy/config` (`~/Imágenes/Screenshots`) y tema GTK `YoRHa-dark` en `~/.themes/YoRHa-dark` para el editor.
- Atajos en `~/.config/hypr/hyprland.lua`: `Print`, `SUPER + Print`, `SUPER + SHIFT + Print` (capturas) y `SUPER + SHIFT + V` (portapapeles).

## Instalación

Clona el repositorio en la ubicación de configuración de Quickshell:

```bash
git clone https://github.com/USUARIO/REPOSITORIO.git ~/.config/quickshell
```

Inicia Quickshell:

```bash
qs
```

---

*Proyecto personal en desarrollo.*
