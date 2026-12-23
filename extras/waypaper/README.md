# waypaper

El instalador **no copia** `~/.config/waypaper/config.ini`: es configuración
del usuario y puede contener un `post_command` propio (por ejemplo, matugen o
wallust para la paleta de otras apps). `waypaper` sigue siendo la fuente de
verdad del fondo; el shell solo lee y actualiza su configuración.

## Configuración esperada

- `awww` aplica imágenes y `mpvpaper` aplica vídeos; el backend es global y el
  selector nativo aplica siempre el mismo fondo a todas las pantallas
  (`monitors = All`).
- Si `use_xdg_state` está activo, el estado vive en
  `~/.local/state/waypaper/state.ini` (`[State]`).
- La paleta del shell es fija (`components/Theme.qml`); no depende de
  `post_command` ni de matugen/wallust.

## Selector nativo en Quickshell

`SUPER + W`, el botón `ABRIR` de la tarjeta `FONDO // WAYPAPER` y
`qs ipc call wallpaper toggle` abren el selector propio del shell
(`modules/WallpaperSelector.qml`), con estética YoRHa y sin ventana GTK:

- Lee la carpeta configurada en waypaper con `scripts/wallpaper-list`,
  respetando `subfolders`, `all_subfolders`, `show_hidden`, `show_gifs_only` y
  `sort`.
- Reutiliza las miniaturas de `~/.cache/waypaper`; para vídeos nuevos sin caché
  intenta generarlas con `ffmpegthumbnailer` o `ffmpeg` (si no están, muestra
  un marcador `VÍDEO`).
- Permite buscar, filtrar por TODO/IMÁGENES/VÍDEOS, navegar con el teclado
  (`↑↓←→`, `Enter` aplica, `Esc` cierra, `F5` recarga) y aplica el fondo a
  todas las pantallas (`monitors = All`).
- `scripts/wallpaper-set <ruta>` actualiza `backend`, `monitors = All` y
  `wallpaper` en `config.ini`/`state.ini`, elige `awww` para imágenes o
  `mpvpaper` para vídeos y aplica con `scripts/wallpaper-restore`.

Para la ventana GTK de waypaper queda el comando `waypaper` (enlazado a
`scripts/waypaper-open`) y `qs ipc call wallpaper external`.

## Cambio automático de backend (ventana GTK)

El instalador enlaza `scripts/waypaper-open` como `~/.local/bin/waypaper`, que
está antes que `/usr/bin` en el `PATH`. Así el comando `waypaper` y
`qs ipc call wallpaper external` abren la ventana GTK con cambio automático:

- Mientras la ventana está abierta, el backend es `mpvpaper`, cuya cuadrícula
  muestra **imágenes y vídeos** (no hay que tocar el desplegable ni recargar).
- Al elegir una imagen, `scripts/wallpaper-post` detiene `mpvpaper` y aplica la
  imagen con `awww` (delegando en `set-wallpaper.sh` para la paleta).
- Al elegir un vídeo, `scripts/wallpaper-post` detiene `awww`/`swww` y deja
  `mpvpaper` como único fondo.
- Al cerrar waypaper, `scripts/waypaper-open` fija en `config.ini` el backend
  real (`awww` para imagen, `mpvpaper` para vídeo) para que el shell y
  `scripts/wallpaper-restore` vean el estado correcto.
- Con argumentos (`waypaper --restore`, `--list`, ...) el lanzador no cambia
  nada; `scripts/wallpaper-restore` además sincroniza el backend con el tipo de
  fondo antes de restaurar.

Para cambiar de vídeo con `mpvpaper` ya en marcha (o pausar/silenciar), waypaper
usa `socat`: instálalo con `sudo pacman -S --needed socat`.

## Post-comando recomendado

Para alternar imagen y vídeo sin dejar procesos de fondo residuales al usar la
ventana GTK o `waypaper --restore`, se usa el puente incluido en el repositorio:

```ini
[Settings]
post_command = ~/.config/quickshell/scripts/wallpaper-post $wallpaper
```

- Imagen: retira `mpvpaper` y delega en `~/.config/hypr/scripts/set-wallpaper.sh`
  si existe, conservando la sincronización de colores.
- Vídeo: retira `awww`/`swww` y omite la regeneración de paleta, que no aplica
  a vídeo.

## Restauración al iniciar

El bloque gestionado de Hyprland ejecuta:

```bash
scripts/wallpaper-restore
```

Ese script lee el estado con `scripts/wallpaper-status`, sincroniza el backend
con el tipo de fondo, retira el backend que no corresponde y llama a
`waypaper --restore` (con `--no-post-command` cuando el backend es
`mpvpaper`).
