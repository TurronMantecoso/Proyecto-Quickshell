#!/usr/bin/env bash
# Instalador de Proyecto Quickshell para Arch Linux + Hyprland.
# Uso: scripts/install.sh [opciones]
# Ejecuta con --dry-run para ver qué haría sin cambiar nada.

set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}"
TARGET="$CONFIG_DIR/quickshell"
HYPR_DIR="$CONFIG_DIR/hypr"

DRY_RUN=0
INSTALL_DEPS=1
INSTALL_OPTIONAL=1
INSTALL_EXTRAS=1
ENABLE_SERVICES=1
INSTALL_BINDS=1
USE_LINK=0
START_QS=0
RESTART_QS=0

if [ -t 1 ]; then
    C_OK=$'\033[32m'; C_WARN=$'\033[33m'; C_ERR=$'\033[31m'; C_DIM=$'\033[2m'; C_OFF=$'\033[0m'
else
    C_OK=""; C_WARN=""; C_ERR=""; C_DIM=""; C_OFF=""
fi

info() { printf '%s==>%s %s\n' "$C_OK" "$C_OFF" "$*"; }
warn() { printf '%sAVISO:%s %s\n' "$C_WARN" "$C_OFF" "$*" >&2; }
err()  { printf '%sERROR:%s %s\n' "$C_ERR" "$C_OFF" "$*" >&2; }
dry()  { printf '%s[dry-run]%s %s\n' "$C_DIM" "$C_OFF" "$*"; }

usage() {
    cat <<'EOF'
Uso: scripts/install.sh [opciones]

Opciones:
  --dry-run        Mostrar las acciones sin ejecutarlas
  --no-deps        No instalar dependencias con pacman
  --no-optional    No instalar dependencias opcionales
  --no-extras      No copiar configs de extras/ (cliphist, swappy, tema)
  --no-services    No habilitar servicios (bluetooth, NetworkManager, cliphist...)
  --no-binds       No añadir los atajos a la configuración de Hyprland
  --link           Si el repo no está en ~/.config/quickshell, enlazarlo ahí
  --start          Arrancar Quickshell al terminar si no está en ejecución
  --restart        Reiniciar Quickshell al terminar
  -h, --help       Mostrar esta ayuda

Ejemplo:
  git clone https://github.com/TurronMantecoso/Proyecto-Quickshell.git ~/.config/quickshell
  ~/.config/quickshell/scripts/install.sh --start
EOF
}

run() {
    if [ "$DRY_RUN" -eq 1 ]; then
        dry "$*"
    else
        "$@"
    fi
}

run_priv() {
    if [ "$DRY_RUN" -eq 1 ]; then
        dry "sudo $*"
    elif [ "$EUID" -eq 0 ]; then
        "$@"
    else
        sudo "$@"
    fi
}

while [ $# -gt 0 ]; do
    case "$1" in
        --dry-run) DRY_RUN=1 ;;
        --no-deps) INSTALL_DEPS=0 ;;
        --no-optional) INSTALL_OPTIONAL=0 ;;
        --no-extras) INSTALL_EXTRAS=0 ;;
        --no-services) ENABLE_SERVICES=0 ;;
        --no-binds) INSTALL_BINDS=0 ;;
        --link) USE_LINK=1 ;;
        --start) START_QS=1 ;;
        --restart) RESTART_QS=1; START_QS=1 ;;
        -h|--help) usage; exit 0 ;;
        *) err "Opción desconocida: $1"; usage >&2; exit 2 ;;
    esac
    shift
done

if [ "$DRY_RUN" -eq 1 ]; then
    info "Modo --dry-run: no se modificará nada."
fi

# ----------------------------------------------------------------------
# 1. Ubicación de la configuración
# ----------------------------------------------------------------------
info "Repositorio: $REPO_DIR"
info "Configuración destino: $TARGET"

if [ "$REPO_DIR" = "$TARGET" ]; then
    info "El repo ya está en la ruta de configuración; no hace falta enlazar."
elif [ -L "$TARGET" ] && [ "$(readlink -f "$TARGET" 2>/dev/null || true)" = "$REPO_DIR" ]; then
    info "El enlace $TARGET ya apunta al repo."
elif [ "$USE_LINK" -eq 1 ]; then
    if [ -e "$TARGET" ] || [ -L "$TARGET" ]; then
        backup="${TARGET}.bak.$(date +%Y%m%d-%H%M%S)"
        info "Respaldando configuración existente en $backup"
        run mv "$TARGET" "$backup"
    fi
    run mkdir -p "$CONFIG_DIR"
    run ln -s "$REPO_DIR" "$TARGET"
    info "Enlace creado: $TARGET -> $REPO_DIR"
else
    err "El repo está en $REPO_DIR, no en $TARGET."
    err "Clónalo directamente en $TARGET o vuelve a ejecutar con --link para enlazarlo."
    exit 1
fi

# ----------------------------------------------------------------------
# 2. Permisos de scripts
# ----------------------------------------------------------------------
if [ -d "$REPO_DIR/scripts" ]; then
    for script in "$REPO_DIR/scripts"/*; do
        [ -f "$script" ] || continue
        if [ ! -x "$script" ]; then
            info "Dando permisos de ejecución a scripts/$(basename "$script")"
            run chmod +x "$script"
        fi
    done
fi

# ----------------------------------------------------------------------
# 3. Dependencias
# ----------------------------------------------------------------------
CORE_PKGS=()
OPTIONAL_PKGS=()

if [ -f "$REPO_DIR/deps.txt" ]; then
    while IFS=' ' read -r tipo pkg resto; do
        [ -n "${tipo:-}" ] || continue
        case "$tipo" in
            \#*) continue ;;
            core) [ -n "${pkg:-}" ] && CORE_PKGS+=("$pkg") ;;
            optional) [ -n "${pkg:-}" ] && OPTIONAL_PKGS+=("$pkg") ;;
        esac
    done < "$REPO_DIR/deps.txt"
fi

if [ "$INSTALL_DEPS" -eq 1 ]; then
    if ! command -v pacman >/dev/null 2>&1; then
        warn "pacman no está disponible; instala manualmente las dependencias de deps.txt."
    else
        WANT_PKGS=("${CORE_PKGS[@]}")
        if [ "$INSTALL_OPTIONAL" -eq 1 ]; then
            WANT_PKGS+=("${OPTIONAL_PKGS[@]}")
        fi

        MISSING=()
        for pkg in "${WANT_PKGS[@]}"; do
            if ! pacman -Qq "$pkg" >/dev/null 2>&1; then
                MISSING+=("$pkg")
            fi
        done

        if [ "${#MISSING[@]}" -eq 0 ]; then
            info "Todas las dependencias seleccionadas ya están instaladas."
        else
            info "Instalando dependencias: ${MISSING[*]}"
            run_priv pacman -S --needed --noconfirm "${MISSING[@]}"
        fi
    fi
else
    info "Instalación de dependencias omitida (--no-deps)."
fi

# ----------------------------------------------------------------------
# 4. Configuraciones externas (extras)
# ----------------------------------------------------------------------
copy_if_missing() {
    local src="$1" dst="$2"
    if [ ! -e "$src" ]; then
        warn "No existe $src; se omite."
        return
    fi
    if [ -e "$dst" ]; then
        info "Ya existe $(basename "$dst") en ${dst%/*}; se conserva."
        return
    fi
    info "Copiando ${dst#"$HOME"/}"
    run mkdir -p "$(dirname "$dst")"
    run cp "$src" "$dst"
    run chmod 644 "$dst"
}

if [ "$INSTALL_EXTRAS" -eq 1 ]; then
    copy_if_missing "$REPO_DIR/extras/cliphist/config" \
        "$CONFIG_DIR/cliphist/config"
    copy_if_missing "$REPO_DIR/extras/cliphist/systemd-user-override.conf" \
        "$CONFIG_DIR/systemd/user/cliphist.service.d/override.conf"
    copy_if_missing "$REPO_DIR/extras/swappy/config" \
        "$CONFIG_DIR/swappy/config"
    copy_if_missing "$REPO_DIR/extras/themes/YoRHa-dark/gtk-3.0/gtk.css" \
        "$HOME/.themes/YoRHa-dark/gtk-3.0/gtk.css"
    copy_if_missing "$REPO_DIR/extras/themes/YoRHa-dark/gtk-3.20/gtk.css" \
        "$HOME/.themes/YoRHa-dark/gtk-3.20/gtk.css"
else
    info "Copia de configuraciones externas omitida (--no-extras)."
fi

# ----------------------------------------------------------------------
# 5. Servicios
# ----------------------------------------------------------------------
service_active() { systemctl is-active --quiet "$1" 2>/dev/null; }
service_enabled() { systemctl is-enabled --quiet "$1" 2>/dev/null; }

ensure_system_service() {
    local unit="$1" required="${2:-no}"
    if service_enabled "$unit" && service_active "$unit"; then
        info "Servicio $unit ya activo."
        return
    fi
    info "Habilitando/iniciando $unit"
    if [ "$DRY_RUN" -eq 1 ]; then
        dry "sudo systemctl enable --now $unit"
        return
    fi
    if ! run_priv systemctl enable --now "$unit"; then
        if [ "$required" = "yes" ]; then
            warn "No se pudo habilitar $unit."
        else
            warn "$unit no se pudo habilitar (opcional, puede activarse por D-Bus)."
        fi
    fi
}

if [ "$ENABLE_SERVICES" -eq 1 ]; then
    if command -v systemctl >/dev/null 2>&1; then
        ensure_system_service bluetooth.service yes
        ensure_system_service NetworkManager.service yes
        ensure_system_service power-profiles-daemon.service no

        if systemctl --user show-environment >/dev/null 2>&1; then
            if systemctl --user is-enabled --quiet cliphist.service 2>/dev/null \
                && systemctl --user is-active --quiet cliphist.service 2>/dev/null; then
                info "Servicio de usuario cliphist.service ya activo."
            else
                info "Habilitando/iniciando cliphist.service (usuario)"
                run systemctl --user daemon-reload || true
                if ! run systemctl --user enable --now cliphist.service 2>/dev/null; then
                    warn "No se pudo habilitar cliphist.service; ejecuta: systemctl --user enable --now cliphist.service"
                fi
            fi
        else
            warn "No hay sesión de systemd --user; habilita cliphist.service manualmente."
        fi
    else
        warn "systemctl no está disponible; se omiten los servicios."
    fi
else
    info "Configuración de servicios omitida (--no-services)."
fi

# ----------------------------------------------------------------------
# 6. Atajos de Hyprland
# ----------------------------------------------------------------------
has_quickshell_binds() {
    grep -q "qs ipc call quicksettings toggle\|quickshell/scripts/screenshot" "$1" 2>/dev/null
}

append_binds() {
    local target="$1" snippet="$2" marker="$3"
    if [ ! -f "$target" ]; then
        return 1
    fi
    if grep -q "$marker" "$target" 2>/dev/null; then
        info "Los atajos ya están en ${target#"$HOME"/} (marcador presente)."
        return 0
    fi
    if has_quickshell_binds "$target"; then
        info "Se detectaron atajos de Quickshell en ${target#"$HOME"/}; no se duplican."
        return 0
    fi
    if [ ! -f "$snippet" ]; then
        warn "No existe el fragmento $snippet; se omiten atajos."
        return 0
    fi
    info "Añadiendo atajos de Quickshell a ${target#"$HOME"/}"
    if [ "$DRY_RUN" -eq 1 ]; then
        dry "cat $snippet >> $target"
    else
        printf '\n' >> "$target"
        cat "$snippet" >> "$target"
    fi
    return 0
}

if [ "$INSTALL_BINDS" -eq 1 ]; then
    if [ -f "$HYPR_DIR/hyprland.lua" ]; then
        append_binds "$HYPR_DIR/hyprland.lua" \
            "$REPO_DIR/extras/hyprland-binds.lua" ">>> quickshell-config >>>"
    elif [ -f "$HYPR_DIR/hyprland.conf" ]; then
        append_binds "$HYPR_DIR/hyprland.conf" \
            "$REPO_DIR/extras/hyprland-binds.conf" ">>> quickshell-config >>>"
    else
        warn "No se encontró $HYPR_DIR/hyprland.lua ni hyprland.conf; añade los atajos de extras/ manualmente."
    fi
else
    info "Instalación de atajos omitida (--no-binds)."
fi

# ----------------------------------------------------------------------
# 7. Arrancar / reiniciar Quickshell
# ----------------------------------------------------------------------
if [ "$START_QS" -eq 1 ]; then
    if [ "$RESTART_QS" -eq 1 ]; then
        if pgrep -x qs >/dev/null 2>&1; then
            info "Reiniciando Quickshell"
            if [ "$DRY_RUN" -eq 1 ]; then
                dry "pkill -x qs && qs -d"
            else
                pkill -x qs || true
                sleep 1
                qs -d
            fi
        else
            info "Arrancando Quickshell"
            run qs -d
        fi
    elif pgrep -x qs >/dev/null 2>&1; then
        info "Quickshell ya está en ejecución; no se reinicia (usa --restart para reiniciarlo)."
    else
        info "Arrancando Quickshell"
        run qs -d
    fi
fi

# ----------------------------------------------------------------------
# Resumen
# ----------------------------------------------------------------------
info "Listo."
cat <<EOF

Siguientes pasos:
  - Si acabas de añadir los atajos de Hyprland, recarga su configuración
    (hyprctl reload) o vuelve a iniciar sesión.
  - Arranca o reinicia Quickshell si hace falta:
      qs -d
      qs ipc call quicksettings toggle
  - Prueba los atajos:
      SUPER + R  (lanzador)
      SUPER + A  (panel de ajustes rápidos)
      SUPER + SHIFT + V  (portapapeles)
      Print / SUPER + Print / SUPER + SHIFT + Print  (capturas)
EOF
