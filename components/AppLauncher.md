# App Launcher - Quickshell

## Descripción

Lanzador de aplicaciones estilo YoRHa / NieR:Automata integrado en Quickshell. Muestra las aplicaciones instaladas en una rejilla de iconos con búsqueda en tiempo real y navegación completa por teclado.

## Características

- **Aplicaciones automáticas**: usa `DesktopEntries` de Quickshell, por lo que detecta las apps instaladas vía archivos `.desktop` y sus iconos del tema del sistema.
- **Búsqueda en tiempo real**: filtra por nombre, nombre genérico, comentario, comando o palabras clave.
- **Navegación con teclado**: flechas para moverse por la rejilla, `Enter` para abrir, `Esc` para cerrar.
- **Overlay propio**: se muestra en una `PanelWindow` transparente a pantalla completa, centrado y por encima de las ventanas, sin recortarse dentro de la barra.
- **Estética sobria**: paleta YoRHa (`#171717`, `#1C1C1A`, `#292929`, `#C8B99F`, `#A58B65`, `#5A554D`), bordes finos y tipografía monoespaciada.
- **Fallback de iconos**: si una app no tiene icono disponible se muestran sus iniciales.

## Uso

1. **Abrir/Cerrar**: usa `SUPER + R` (bind configurado en Hyprland) o `qs ipc call launcher toggle`.
2. **Buscar**: escribe directamente al abrir; el campo recibe el foco automáticamente.
3. **Navegar**: usa `↑ ↓ ← →` para mover la selección.
4. **Abrir**: `Enter` o clic sobre la aplicación.
5. **Cerrar**: `Esc` o clic fuera del panel.

## Atajo global e IPC

En `shell.qml` hay un `IpcHandler` con objetivo `launcher`:

```bash
qs ipc call launcher toggle
qs ipc call launcher open
qs ipc call launcher close
```

En Hyprland se invoca con `hl.bind(mainMod .. " + R", hl.dsp.exec_cmd("qs ipc call launcher toggle"))`. También existe un `GlobalShortcut` con identificador `quickshell:launcher` si prefieres usar `global`.

## Detalles de implementación

- `shell.qml` usa `ShellRoot` con dos `PanelWindow`: la barra superior y el overlay del lanzador.
- El overlay usa `WlrLayershell.layer: WlrLayer.Overlay`, `ExclusionMode.Ignore` y foco exclusivo de teclado solo mientras está abierto.
- `AppLauncher.qml` es un `Rectangle` con un `GridView` cuyo modelo es la lista filtrada de `DesktopEntries.applications.values`.
- La ejecución usa `Quickshell.execDetached([...])` con el comando ya separado en argumentos de cada entrada `.desktop`. Si la entrada requiere terminal, se envuelve con `alacritty -e`.
- La paleta y dimensiones del panel están definidas como propiedades en la parte superior de `AppLauncher.qml`.

## Dependencias

- Quickshell 0.3+
- Hyprland (para workspaces y el atajo global)
- Iconos del tema del sistema para las aplicaciones `.desktop`
