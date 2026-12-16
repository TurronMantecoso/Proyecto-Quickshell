# Quickshell Configuration

Configuración personal de **Quickshell** para Hyprland.

Proyecto en desarrollo enfocado en personalizar la interfaz del escritorio mediante componentes QML, indicadores del sistema y elementos visuales propios.

## Características

- Barra superior personalizada.
- Workspaces de Hyprland con animaciones.
- Reloj con actualización automática.
- Indicador de audio integrado con PipeWire.
- Indicador de conexión de red: Wi-Fi y Ethernet.
- Iconografía SVG.
- Tooltips informativos en batería, CPU, red y volumen.
- OSD de volumen y **OSD de brillo**.
- **Escalado automático** según la densidad de la pantalla (`components/Ui.qml`, override con `Ui.manualFactor`).
- **App Launcher integrado** con rejilla de iconos y búsqueda.

## Estructura

```text
quickshell/
├── assets/
│   └── icons/
│       ├── battery-*.svg
│       ├── cpu.svg
│       ├── ethernet-port.svg
│       ├── volume-*.svg
│       ├── wifi-*.svg
│       ├── terminal.svg
│       ├── firefox.svg
│       ├── music.svg
│       ├── video.svg
│       ├── files.svg
│       ├── settings.svg
│       ├── search.svg
│       ├── code.svg
│       ├── image.svg
│       ├── calc.svg
│       ├── discord.svg
│       ├── spotify.svg
│       ├── calendar.svg
│       ├── notifications.svg
│       ├── lockdown-*.svg
│       └── github.svg
├── components/
│   ├── Audio.qml
│   ├── Clock.qml
│   ├── NetworkStatus.qml
│   ├── StatusIcon.qml
│   ├── Cpu.qml
│   ├── Ui.qml
│   ├── qmldir
│   ├── Workspace.qml
│   ├── AppLauncher.qml
│   └── AppLauncher.md
├── modules/
│   ├── VolumeOSD.qml
│   └── BrightnessOSD.qml
├── scripts/
│   └── brightness-step
├── shell.qml
├── Pendientes.md
├── README.md
└── .gitignore
```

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
