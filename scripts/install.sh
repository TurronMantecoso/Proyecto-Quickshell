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
  --no-extras      No copiar configs de extras/ (cliphist, tema, hyprlock/hypridle)
  --no-services    No habilitar servicios (bluetooth, NetworkManager, cliphist...)
  --no-binds       No añadir atajos ni ajustes de Quickshell a Hyprland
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
        MISSING_CORE=()
        for pkg in "${CORE_PKGS[@]}"; do
            if ! pacman -Qq "$pkg" >/dev/null 2>&1; then
                MISSING_CORE+=("$pkg")
            fi
        done

        MISSING_OPTIONAL=()
        if [ "$INSTALL_OPTIONAL" -eq 1 ]; then
            for pkg in "${OPTIONAL_PKGS[@]}"; do
                if ! pacman -Qq "$pkg" >/dev/null 2>&1; then
                    MISSING_OPTIONAL+=("$pkg")
                fi
            done
        fi

        # Las dependencias núcleo se instalan juntas: si falla una, conviene
        # saberlo antes de continuar con el resto del instalador.
        if [ "${#MISSING_CORE[@]}" -gt 0 ]; then
            info "Instalando dependencias núcleo: ${MISSING_CORE[*]}"
            if ! run_priv pacman -S --needed --noconfirm "${MISSING_CORE[@]}"; then
                err "No se pudieron instalar las dependencias núcleo: ${MISSING_CORE[*]}"
                exit 1
            fi
        fi

        # Las opcionales se instalan una a una: si alguna no está en los repos
        # (o falla en AUR), el resto del sistema sigue funcionando.
        for pkg in "${MISSING_OPTIONAL[@]}"; do
            if pacman -Si "$pkg" >/dev/null 2>&1; then
                info "Instalando dependencia opcional: $pkg"
                if ! run_priv pacman -S --needed --noconfirm "$pkg"; then
                    warn "No se pudo instalar $pkg; se continúa sin él."
                fi
            elif command -v paru >/dev/null 2>&1 || command -v yay >/dev/null 2>&1; then
                helper="paru"
                command -v paru >/dev/null 2>&1 || helper="yay"
                if [ "$EUID" -eq 0 ]; then
                    warn "$pkg no está en los repos y no se puede usar $helper como root; instálalo manualmente."
                else
                    info "Instalando dependencia opcional desde AUR con $helper: $pkg"
                    if ! run "$helper" -S --needed --noconfirm "$pkg"; then
                        warn "No se pudo instalar $pkg con $helper; se continúa sin él."
                    fi
                fi
            else
                warn "$pkg no está en los repos y no hay paru/yay para instalarlo desde AUR; se omite."
            fi
        done

        if [ "${#MISSING_CORE[@]}" -eq 0 ] && [ "${#MISSING_OPTIONAL[@]}" -eq 0 ]; then
            info "Todas las dependencias seleccionadas ya están instaladas."
        fi
    fi
else
    info "Instalación de dependencias omitida (--no-deps)."
fi

# ----------------------------------------------------------------------
# 3b. Tema de iconos (iconos de apps y bandeja del sistema)
# ----------------------------------------------------------------------
ICON_THEME="Tulasi.Noir"
ICON_FALLBACK="Papirus-Dark"
ICON_THEME_URL="https://github.com/ShringarStudio/Tulasi.Noir.git"
ICON_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/icons/$ICON_THEME"

install_icon_theme() {
    local local_src="$REPO_DIR/assets/icons/$ICON_THEME"

    if [ -d "$ICON_DIR/scalable" ]; then
        info "Tema de iconos $ICON_THEME ya instalado en ${ICON_DIR#"$HOME"/}"
    elif [ -d "$local_src/scalable" ]; then
        info "Instalando tema de iconos $ICON_THEME desde assets/icons/$ICON_THEME"
        [ "$DRY_RUN" -eq 1 ] || mkdir -p "$ICON_DIR"
        run cp -r "$local_src/scalable" "$ICON_DIR/"
        run cp "$local_src/index.theme" "$local_src/LICENSE" "$ICON_DIR/"
    elif [ "$DRY_RUN" -eq 1 ]; then
        dry "git clone --depth=1 $ICON_THEME_URL y copiar scalable/, index.theme y LICENSE a $ICON_DIR"
        dry "ajustar Name/Inherits en $ICON_DIR/index.theme ($ICON_THEME, fallback $ICON_FALLBACK)"
        dry "gtk-update-icon-cache -f -t $ICON_DIR"
        return
    elif command -v git >/dev/null 2>&1; then
        info "Descargando tema de iconos $ICON_THEME desde GitHub..."
        local tmp
        tmp="$(mktemp -d)"
        if git clone --depth=1 "$ICON_THEME_URL" "$tmp/repo" >/dev/null 2>&1 \
            && [ -d "$tmp/repo/scalable" ]; then
            mkdir -p "$ICON_DIR"
            cp -r "$tmp/repo/scalable" "$ICON_DIR/"
            cp "$tmp/repo/index.theme" "$tmp/repo/LICENSE" "$ICON_DIR/"
            info "Tema de iconos $ICON_THEME instalado en ${ICON_DIR#"$HOME"/}"
        else
            warn "No se pudo descargar $ICON_THEME; se usará $ICON_FALLBACK como alternativa."
            rm -rf "$tmp"
            return
        fi
        rm -rf "$tmp"
    else
        warn "git no está disponible y no hay copia local en assets/icons/$ICON_THEME; se usará $ICON_FALLBACK."
        return
    fi

    if [ -f "$ICON_DIR/index.theme" ]; then
        local desired_inherits="$ICON_FALLBACK,breeze-dark,Adwaita,hicolor"
        if ! grep -q "^Name=$ICON_THEME$" "$ICON_DIR/index.theme" \
            || ! grep -q "^Inherits=$desired_inherits$" "$ICON_DIR/index.theme"; then
            if [ "$DRY_RUN" -eq 1 ]; then
                dry "ajustar Name/Inherits en $ICON_DIR/index.theme ($ICON_THEME, fallback $ICON_FALLBACK)"
            else
                sed -i "s/^Name=.*/Name=$ICON_THEME/; s/^Inherits=.*/Inherits=$desired_inherits/" "$ICON_DIR/index.theme"
            fi
        fi
        if command -v gtk-update-icon-cache >/dev/null 2>&1; then
            run gtk-update-icon-cache -f -t "$ICON_DIR" >/dev/null 2>&1 || true
        fi
    fi
}

install_icon_theme

set_icon_theme() {
    local theme="$ICON_THEME"
    local user_icons="${XDG_DATA_HOME:-$HOME/.local/share}/icons"
    if [ ! -d "$ICON_DIR" ] && [ ! -d "/usr/share/icons/$ICON_THEME" ] && [ "$DRY_RUN" -eq 0 ]; then
        theme="$ICON_FALLBACK"
        warn "$ICON_THEME no está instalado; usando $ICON_FALLBACK."
    fi

    if [ -d "/usr/share/icons/$theme" ] || [ -d "$user_icons/$theme" ] || [ "$DRY_RUN" -eq 1 ]; then
        if command -v gsettings >/dev/null 2>&1; then
            if [ "$DRY_RUN" -eq 1 ]; then
                dry "gsettings set org.gnome.desktop.interface icon-theme $theme"
            else
                gsettings set org.gnome.desktop.interface icon-theme "$theme" 2>/dev/null || true
            fi
        fi

        for gtk_ver in 3.0 4.0; do
            cfg="$CONFIG_DIR/gtk-$gtk_ver/settings.ini"
            if [ -f "$cfg" ] && grep -q '^gtk-icon-theme-name=' "$cfg"; then
                if [ "$DRY_RUN" -eq 1 ]; then
                    dry "sed -i 's/^gtk-icon-theme-name=.*/gtk-icon-theme-name=$theme/' $cfg"
                else
                    sed -i "s/^gtk-icon-theme-name=.*/gtk-icon-theme-name=$theme/" "$cfg"
                fi
            elif [ -f "$cfg" ]; then
                if [ "$DRY_RUN" -eq 1 ]; then
                    dry "añadir gtk-icon-theme-name=$theme a $cfg"
                else
                    printf '\ngtk-icon-theme-name=%s\n' "$theme" >> "$cfg"
                fi
            else
                if [ "$DRY_RUN" -eq 1 ]; then
                    dry "crear $cfg con gtk-icon-theme-name=$theme"
                else
                    mkdir -p "$(dirname "$cfg")"
                    printf '[Settings]\ngtk-icon-theme-name=%s\n' "$theme" > "$cfg"
                fi
            fi
        done

        xsettings="$CONFIG_DIR/xsettingsd/xsettingsd.conf"
        if [ -f "$xsettings" ] && grep -q 'IconThemeName' "$xsettings"; then
            if [ "$DRY_RUN" -eq 1 ]; then
                dry "actualizar IconThemeName en $xsettings"
            else
                sed -i "s/^Net\/IconThemeName .*/Net\/IconThemeName \"$theme\"/" "$xsettings"
            fi
        fi
    else
        warn "No se encontró $theme; instala papirus-icon-theme."
    fi

    # Un index.theme local incompleto de hicolor oculta los iconos del sistema.
    user_hicolor="$user_icons/hicolor"
    user_idx="$user_hicolor/index.theme"
    sys_idx="/usr/share/icons/hicolor/index.theme"
    if [ -f "$user_idx" ] && ! grep -q 'scalable/apps' "$user_idx" && [ -f "$sys_idx" ]; then
        info "Corrigiendo índice hicolor local incompleto: $user_idx"
        if [ "$DRY_RUN" -eq 1 ]; then
            dry "respaldar $user_idx y regenerarlo desde $sys_idx"
        else
            cp "$user_idx" "$user_idx.bak.$(date +%Y%m%d-%H%M%S)"
            {
                cat "$sys_idx"
                grep -q '\[scalable/status\]' "$sys_idx" \
                    || printf '\n[scalable/status]\nSize=16\nMinSize=8\nMaxSize=512\nContext=Status\nType=Scalable\n'
            } > "$user_idx"
            if command -v gtk-update-icon-cache >/dev/null 2>&1; then
                gtk-update-icon-cache -f -t "$user_hicolor" >/dev/null 2>&1 || true
            fi
        fi
    fi
}

set_icon_theme

# ----------------------------------------------------------------------
# 3c. Fuente tipográfica (Departure Mono)
# ----------------------------------------------------------------------
install_fonts() {
    local src_font="$REPO_DIR/assets/fonts/DepartureMono-Regular.otf"
    local dst_dir="${XDG_DATA_HOME:-$HOME/.local/share}/fonts/DepartureMono"
    local dst_font="$dst_dir/DepartureMono-Regular.otf"

    if [ ! -f "$src_font" ]; then
        warn "No se encontró $src_font; se omite instalación de fuente."
        return
    fi

    if [ ! -f "$dst_font" ]; then
        info "Instalando fuente Departure Mono en ${dst_dir#"$HOME"/}"
        run mkdir -p "$dst_dir"
        run cp "$src_font" "$dst_font"
        run chmod 644 "$dst_font"
    else
        info "Fuente Departure Mono ya instalada."
    fi

    # Configuración fontconfig del usuario: hace que Departure Mono sea la
    # fuente predeterminada de todas las aplicaciones (con fallback para
    # emoji e iconos que la fuente no incluye).
    local fontconfig_src="$REPO_DIR/extras/fontconfig/fonts.conf"
    local fontconfig_dir="${XDG_CONFIG_HOME:-$HOME/.config}/fontconfig"
    local fontconfig_dst="$fontconfig_dir/fonts.conf"

    if [ -f "$fontconfig_src" ]; then
        if [ ! -e "$fontconfig_dst" ]; then
            info "Instalando fontconfig de Departure Mono"
            run mkdir -p "$fontconfig_dir"
            run cp "$fontconfig_src" "$fontconfig_dst"
            run chmod 644 "$fontconfig_dst"
        else
            info "fontconfig del usuario ya existe; se conserva."
        fi
    fi

    if command -v fc-cache >/dev/null 2>&1; then
        if [ "$DRY_RUN" -eq 1 ]; then
            dry "fc-cache -f"
        else
            fc-cache -f >/dev/null 2>&1 || true
        fi
    fi
}

# Aplica Departure Mono a GTK/GNOME y xsettingsd para que el cambio llegue a
# todas las aplicaciones, no solo a Quickshell.
set_system_fonts() {
    local family="Departure Mono"
    local normal="$family 11"
    local document="$family 12"
    local mono="$family 11"

    if command -v gsettings >/dev/null 2>&1; then
        if [ "$DRY_RUN" -eq 1 ]; then
            dry "gsettings set org.gnome.desktop.interface font-name '$normal'"
            dry "gsettings set org.gnome.desktop.interface document-font-name '$document'"
            dry "gsettings set org.gnome.desktop.interface monospace-font-name '$mono'"
            dry "gsettings set org.gnome.desktop.wm.preferences titlebar-font '$normal'"
        else
            gsettings set org.gnome.desktop.interface font-name "$normal" 2>/dev/null || true
            gsettings set org.gnome.desktop.interface document-font-name "$document" 2>/dev/null || true
            gsettings set org.gnome.desktop.interface monospace-font-name "$mono" 2>/dev/null || true
            gsettings set org.gnome.desktop.wm.preferences titlebar-font "$normal" 2>/dev/null || true
        fi
    fi

    for gtk_ver in 3.0 4.0; do
        cfg="$CONFIG_DIR/gtk-$gtk_ver/settings.ini"
        if [ -f "$cfg" ]; then
            if grep -q '^gtk-font-name=' "$cfg"; then
                if [ "$DRY_RUN" -eq 1 ]; then
                    dry "sed -i 's/^gtk-font-name=.*/gtk-font-name=$normal/' $cfg"
                else
                    sed -i "s/^gtk-font-name=.*/gtk-font-name=$normal/" "$cfg"
                fi
            else
                if [ "$DRY_RUN" -eq 1 ]; then
                    dry "añadir gtk-font-name=$normal a $cfg"
                else
                    sed -i "/^\[Settings\]/a gtk-font-name=$normal" "$cfg"
                fi
            fi
        fi
    done

    xsettings="$CONFIG_DIR/xsettingsd/xsettingsd.conf"
    if [ -f "$xsettings" ]; then
        if grep -q '^Gtk/FontName' "$xsettings"; then
            if [ "$DRY_RUN" -eq 1 ]; then
                dry "actualizar Gtk/FontName en $xsettings"
            else
                sed -i "s|^Gtk/FontName .*|Gtk/FontName \"$normal\"|" "$xsettings"
            fi
        else
            if [ "$DRY_RUN" -eq 1 ]; then
                dry "añadir Gtk/FontName a $xsettings"
            else
                sed -i "/^Net\/ThemeName/a Gtk/FontName \"$normal\"" "$xsettings"
            fi
        fi
    fi
}

install_fonts
set_system_fonts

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
    copy_if_missing "$REPO_DIR/extras/hyprlock/hyprlock.conf" \
        "$HYPR_DIR/hyprlock.conf"
    copy_if_missing "$REPO_DIR/extras/hypridle/hypridle.conf" \
        "$HYPR_DIR/hypridle.conf"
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

backup_file() {
    local target="$1"
    local backup="${target}.bak.$(date +%Y%m%d-%H%M%S)"
    info "Respaldando ${target#"$HOME"/} en ${backup#"$HOME"/}"
    if [ "$DRY_RUN" -eq 1 ]; then
        dry "cp -p $target $backup"
    else
        cp -p "$target" "$backup"
    fi
}

# Añade o actualiza el bloque gestionado entre marcadores sin tocar nada fuera
# de él. Si el bloque ya existe, lo reemplaza por el fragmento actual.
install_binds_block() {
    local target="$1" snippet="$2" kind="$3"
    local start end

    if [ "$kind" = "lua" ]; then
        start="-- >>> quickshell-config >>>"
        end="-- <<< quickshell-config <<<"
    else
        start="# >>> quickshell-config >>>"
        end="# <<< quickshell-config <<<"
    fi

    if [ ! -f "$target" ]; then
        warn "No existe ${target#"$HOME"/}; se omiten atajos."
        return 0
    fi
    if [ ! -f "$snippet" ]; then
        warn "No existe el fragmento $snippet; se omiten atajos."
        return 0
    fi

    if grep -qxF -- "$start" "$target" 2>/dev/null && grep -qxF -- "$end" "$target" 2>/dev/null; then
        local tmp actual
        tmp="$(mktemp)"
        actual="$(mktemp)"

        awk -v start="$start" -v end="$end" -v snippet="$snippet" '
            $0 == start {
                while ((getline linea < snippet) > 0) print linea
                close(snippet)
                skip = 1
                next
            }
            skip && $0 == end { skip = 0; next }
            !skip { print }
        ' "$target" > "$tmp"

        awk -v start="$start" -v end="$end" '
            $0 == start { print; dentro = 1; next }
            dentro { print }
            dentro && $0 == end { exit }
        ' "$target" > "$actual"

        if cmp -s "$actual" "$snippet"; then
            info "Atajos de Quickshell ya actualizados en ${target#"$HOME"/}."
            rm -f "$tmp" "$actual"
            return 0
        fi

        info "Actualizando bloque gestionado de Quickshell en ${target#"$HOME"/}"
        if [ "$DRY_RUN" -eq 1 ]; then
            backup_file "$target"
            dry "reemplazar el bloque entre '$start' y '$end' con $snippet (sin tocar el resto)"
            rm -f "$tmp" "$actual"
            return 0
        fi

        if ! grep -qxF -- "$end" "$tmp"; then
            warn "No se pudo reconstruir el bloque gestionado; no se modifica ${target#"$HOME"/}."
            rm -f "$tmp" "$actual"
            return 0
        fi

        backup_file "$target"
        cat "$tmp" > "$target"
        rm -f "$tmp" "$actual"
        return 0
    fi

    if has_quickshell_binds "$target"; then
        info "Se detectaron atajos de Quickshell en ${target#"$HOME"/}; no se duplican."
        return 0
    fi

    info "Añadiendo atajos de Quickshell a ${target#"$HOME"/}"
    if [ "$DRY_RUN" -eq 1 ]; then
        dry "cat $snippet >> $target"
    else
        backup_file "$target"
        printf '\n' >> "$target"
        cat "$snippet" >> "$target"
    fi
    return 0
}

ensure_hyprland_settings() {
    local target="$1" kind="$2"

    if [ "$kind" = "lua" ]; then
        if ! grep -qE '^[[:space:]]*hl\.env\([^)]*QT_QPA_PLATFORMTHEME' "$target" 2>/dev/null; then
            info "Añadiendo QT_QPA_PLATFORMTHEME=gtk3 a ${target#"$HOME"/}"
            if [ "$DRY_RUN" -eq 1 ]; then
                dry "printf 'hl.env(\"QT_QPA_PLATFORMTHEME\", \"gtk3\")\\n' >> $target"
            else
                printf '\nhl.env("QT_QPA_PLATFORMTHEME", "gtk3")\n' >> "$target"
            fi
        fi
        if ! grep -q 'quickshell/scripts/brightness-step restore' "$target" 2>/dev/null; then
            info "Añadiendo autostart de brillo (brightness-step restore) a ${target#"$HOME"/}"
            if [ "$DRY_RUN" -eq 1 ]; then
                dry "añadir hl.on(\"hyprland.start\", ...) con brightness-step restore a $target"
            else
                printf '\nhl.on("hyprland.start", function()\n    hl.exec_cmd("$HOME/.config/quickshell/scripts/brightness-step restore")\nend)\n' >> "$target"
            fi
        fi
    else
        if ! grep -qE '^[[:space:]]*(env[[:space:]]*=[[:space:]]*QT_QPA_PLATFORMTHEME|export[[:space:]]+QT_QPA_PLATFORMTHEME[[:space:]]*=)' "$target" 2>/dev/null; then
            info "Añadiendo QT_QPA_PLATFORMTHEME=gtk3 a ${target#"$HOME"/}"
            if [ "$DRY_RUN" -eq 1 ]; then
                dry "printf 'env = QT_QPA_PLATFORMTHEME,gtk3\\n' >> $target"
            else
                printf '\nenv = QT_QPA_PLATFORMTHEME,gtk3\n' >> "$target"
            fi
        fi
        if ! grep -q 'quickshell/scripts/brightness-step restore' "$target" 2>/dev/null; then
            info "Añadiendo autostart de brillo (brightness-step restore) a ${target#"$HOME"/}"
            if [ "$DRY_RUN" -eq 1 ]; then
                dry "printf 'exec-once = ~/.config/quickshell/scripts/brightness-step restore\\n' >> $target"
            else
                printf '\nexec-once = ~/.config/quickshell/scripts/brightness-step restore\n' >> "$target"
            fi
        fi
    fi
}

if [ "$INSTALL_BINDS" -eq 1 ]; then
    if [ -f "$HYPR_DIR/hyprland.lua" ]; then
        install_binds_block "$HYPR_DIR/hyprland.lua" \
            "$REPO_DIR/extras/hyprland-binds.lua" lua
        ensure_hyprland_settings "$HYPR_DIR/hyprland.lua" lua
    elif [ -f "$HYPR_DIR/hyprland.conf" ]; then
        install_binds_block "$HYPR_DIR/hyprland.conf" \
            "$REPO_DIR/extras/hyprland-binds.conf" conf
        ensure_hyprland_settings "$HYPR_DIR/hyprland.conf" conf
    else
        warn "No se encontró $HYPR_DIR/hyprland.lua ni hyprland.conf; añade los atajos y ajustes de extras/ manualmente."
    fi
else
    info "Instalación de atajos y ajustes de Hyprland omitida (--no-binds)."
fi

# ----------------------------------------------------------------------
# 6b. Lanzador de waypaper (cambio automático de backend)
# ----------------------------------------------------------------------
if [ -f "$TARGET/scripts/waypaper-open" ]; then
    LOCAL_BIN="${XDG_BIN_HOME:-$HOME/.local/bin}"
    WAYPAPER_LINK="$LOCAL_BIN/waypaper"
    WAYPAPER_WRAPPER="$TARGET/scripts/waypaper-open"
    if [ -L "$WAYPAPER_LINK" ] && [ "$(readlink -f "$WAYPAPER_LINK" 2>/dev/null || true)" = "$(readlink -f "$WAYPAPER_WRAPPER" 2>/dev/null || true)" ]; then
        info "Lanzador de waypaper ya enlazado en ${WAYPAPER_LINK#"$HOME"/}."
    else
        if [ -e "$WAYPAPER_LINK" ] || [ -L "$WAYPAPER_LINK" ]; then
            backup_file "$WAYPAPER_LINK"
        fi
        info "Enlazando lanzador de waypaper en ${WAYPAPER_LINK#"$HOME"/} -> $WAYPAPER_WRAPPER"
        run mkdir -p "$LOCAL_BIN"
        run ln -sfn "$WAYPAPER_WRAPPER" "$WAYPAPER_LINK"
    fi
else
    warn "No existe $TARGET/scripts/waypaper-open; se omite el lanzador de waypaper."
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
  - Si acabas de añadir los atajos o ajustes de Hyprland, recarga su
    configuración (hyprctl reload) o vuelve a iniciar sesión.
  - Arranca o reinicia Quickshell si hace falta:
      qs -d
      qs ipc call quicksettings toggle
  - Prueba los atajos:
      SUPER + L  (bloquear sesión con hyprlock)
      SUPER + R  (lanzador)
      SUPER + A  (panel de ajustes rápidos)
      SUPER + W  (selector nativo de fondos)
      SUPER + SHIFT + V  (portapapeles)
      Print / SUPER + Print / SUPER + SHIFT + Print  (capturas)
  - hypridle se inicia con Hyprland y gestiona pantalla apagada,
    bloqueo y suspensión por inactividad (~/.config/hypr/hypridle.conf).
EOF
