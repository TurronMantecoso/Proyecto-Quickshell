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

## Estructura

```text
quickshell/
├── assets/
│   └── icons/
├── components/
│   ├── Audio.qml
│   ├── Clock.qml
│   ├── NetworkStatus.qml
│   ├── StatusIcon.qml
│   └── Workspace.qml
└── shell.qml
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
