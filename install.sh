#!/usr/bin/env bash
# SilentSDDM installer
#   ./install.sh                    install deps, theme, fonts and enable the theme
#   ./install.sh --skip-deps        don't touch the package manager
#   ./install.sh --skip-fonts       don't install the bundled fonts
#   ./install.sh --greeter=wayland  run the login screen on Wayland (weston, or kwin if installed)
#   ./install.sh --greeter=x11      run the login screen on X11 (SDDM's default; needs xorg-server)
#   ./install.sh --enable-sddm      make SDDM the display manager at next boot (disables the current one)
#   ./install.sh --uninstall        remove the theme and its SDDM config drop-in
# After installing, use ./update.sh to push changes from this repo to the installed theme.
set -euo pipefail

green='\033[0;32m'
red='\033[0;31m'
yellow='\033[0;33m'
cyan='\033[0;36m'
grey='\033[2;37m'
reset='\033[0m'

info () { echo -e "${grey}$*${reset}"; }
ok ()   { echo -e "${green}$*${reset}"; }
warn () { echo -e "${yellow}[WARNING] $*${reset}" >&2; }
die ()  { echo -e "${red}[ERROR] $*${reset}" >&2; exit 1; }

SHPATH=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd) || die "Cannot resolve script directory."

# All paths can be overridden from the environment (handy for packaging and testing).
: "${THEMES_DIR:=/usr/share/sddm/themes}"
: "${FONTS_DIR:=/usr/share/fonts}"
: "${SDDM_CONF:=/etc/sddm.conf}"
: "${SDDM_CONF_DIR:=/etc/sddm.conf.d}"
: "${SDDM_SYS_CONF_DIR:=/usr/lib/sddm/sddm.conf.d}"
: "${DM_LINK:=/etc/systemd/system/display-manager.service}"
: "${BACKUP_DIR:=/var/backups/silent-sddm}"
export THEMES_DIR BACKUP_DIR
THEME_NAME=silent
THEME_DIR="${THEMES_DIR}/${THEME_NAME}"
# SDDM loads /usr/lib/sddm/sddm.conf.d, then /etc/sddm.conf.d/*.conf alphabetically, then
# /etc/sddm.conf; later files win. "silent.conf" sorts after KDE's "kde_settings.conf".
DROPIN="${SDDM_CONF_DIR}/silent.conf"

SKIP_DEPS=0 SKIP_FONTS=0 UNINSTALL=0 ENABLE_SDDM=0 GREETER=auto COMPOSITOR=""
for arg in "$@"; do
    case "$arg" in
        --skip-deps)   SKIP_DEPS=1 ;;
        --skip-fonts)  SKIP_FONTS=1 ;;
        --uninstall)   UNINSTALL=1 ;;
        --enable-sddm) ENABLE_SDDM=1 ;;
        --greeter=x11|--greeter=wayland) GREETER=${arg#*=} ;;
        -h|--help)     sed -n '2,10p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) die "Unknown option: $arg (see --help)" ;;
    esac
done

# Use sudo only when not already root.
if [[ $EUID -eq 0 ]]; then
    SUDO=()
else
    command -v sudo &>/dev/null || die "This script needs root. Install sudo or run it as root."
    SUDO=(sudo)
fi
as_root () { "${SUDO[@]}" "$@"; }

# Print the value of <key> in [<section>] of an INI file (last occurrence wins, like SDDM).
ini_get () {
    local file=$1 section=$2 key=$3
    [[ -r $file ]] || return 0
    awk -v s="[$section]" -v k="$key" '
        /^[[:space:]]*\[/ { in_s = ($0 == s); next }
        in_s && $0 ~ "^[[:space:]]*" k "[[:space:]]*=" { sub(/^[^=]*=[[:space:]]*/, ""); v = $0; found = 1 }
        END { if (found) print v }' "$file"
}

# Value SDDM will actually use, following its load order.
effective_get () {
    local f v out=""
    for f in "$SDDM_SYS_CONF_DIR"/*.conf "$SDDM_CONF_DIR"/*.conf "$SDDM_CONF"; do
        [[ -f $f ]] || continue
        v=$(ini_get "$f" "$1" "$2")
        [[ -n $v ]] && out=$v
    done
    echo "$out"
}

# ---- greeter display server -------------------------------------------------
# On niri-only systems (e.g. CachyOS's niri edition) Xorg is often missing, and SDDM's
# greeter runs on X11 by default, so the login screen would fail to start.
resolve_greeter () {
    if [[ $GREETER == auto ]]; then
        # Keep the choice from a previous run of this script.
        local prev
        prev=$(ini_get "$DROPIN" General DisplayServer)
        [[ -n $prev ]] && GREETER=$prev
    fi
    if [[ $GREETER == wayland ]]; then
        if command -v kwin_wayland &>/dev/null; then
            COMPOSITOR="kwin_wayland --drm --no-lockscreen --no-global-shortcuts --locale1"
        else
            COMPOSITOR="weston --shell=kiosk"
        fi
    fi
}

greeter_needs_xorg () {
    [[ $GREETER == x11 ]] && return 0
    [[ $GREETER == wayland ]] && return 1
    local ds
    ds=$(effective_get General DisplayServer)
    [[ ${ds:-x11} == x11* ]]
}

install_dependencies () {
    local -a cmd extra=()
    if command -v pacman &>/dev/null; then
        # Only add what's missing, so the default list stays the same as upstream.
        if greeter_needs_xorg && ! command -v Xorg &>/dev/null; then
            extra+=(xorg-server)
        fi
        if [[ $GREETER == wayland ]]; then
            extra+=(qt6-wayland)
            [[ $COMPOSITOR == weston* ]] && extra+=(weston)
            [[ $COMPOSITOR == kwin* ]] && extra+=(layer-shell-qt)
        fi
        cmd=(pacman -S --needed sddm qt6-svg qt6-virtualkeyboard qt6-multimedia-ffmpeg qt6-imageformats rsync "${extra[@]}")
    elif command -v xbps-install &>/dev/null; then
        cmd=(xbps-install sddm qt6-svg qt6-virtualkeyboard qt6-multimedia qt6-imageformats)
    elif command -v dnf &>/dev/null; then
        cmd=(dnf install sddm qt6-qtsvg qt6-qtvirtualkeyboard qt6-qtmultimedia qt6-qtimageformats)
    elif command -v emerge &>/dev/null; then
        # emerge needs root too; pass USE through env so it survives sudo.
        cmd=(env USE=ffmpeg emerge -avu dev-qt/qtsvg dev-qt/qtvirtualkeyboard dev-qt/qtmultimedia dev-qt/qtimageformats x11-misc/sddm)
    elif command -v zypper &>/dev/null; then
        cmd=(zypper install sddm-qt6 libQt6Svg6 qt6-virtualkeyboard qt6-virtualkeyboard-imports qt6-multimedia qt6-multimedia-imports qt6-imageformats)
    else
        warn "Unsupported package manager. Install the dependencies manually:\n  ${cyan}https://github.com/uiriansan/SilentSDDM/wiki#dependencies${reset}"
        return 0
    fi
    local pm=${cmd[0]}
    [[ $pm == env ]] && pm=emerge
    info "Installing dependencies with '${pm}'..."
    as_root "${cmd[@]}" || warn "Dependency installation failed or was cancelled; continuing."
}

copy_files () {
    info "Installing theme to '${THEME_DIR}/'..."
    # update.sh holds the copy logic, so installing and updating behave the same.
    "$SHPATH/update.sh"
}

copy_fonts () {
    info "Installing fonts to '${FONTS_DIR}/'..."
    as_root mkdir -p -- "$FONTS_DIR"
    as_root cp -r -- "$SHPATH/fonts/redhat" "$SHPATH/fonts/redhat-vf" "$FONTS_DIR/"
    if command -v fc-cache &>/dev/null; then
        as_root fc-cache -f "$FONTS_DIR" >/dev/null || warn "fc-cache failed."
    fi
}

apply_theme () {
    local greeter_env="QML2_IMPORT_PATH=${THEME_DIR}/components/,QT_IM_MODULE=qtvirtualkeyboard"
    [[ ${COMPOSITOR:-} == kwin* ]] && greeter_env+=",QT_WAYLAND_SHELL_INTEGRATION=layer-shell"

    info "Writing '${DROPIN}'..."
    as_root mkdir -p -- "$SDDM_CONF_DIR"
    {
        echo "# Managed by SilentSDDM install.sh; remove with ./install.sh --uninstall"
        echo "[Theme]"
        echo "Current=${THEME_NAME}"
        echo
        echo "[General]"
        echo "InputMethod=qtvirtualkeyboard"
        echo "# InputMethod doesn't export QT_IM_MODULE, so set it explicitly."
        echo "GreeterEnvironment=${greeter_env}"
        if [[ $GREETER == x11 || $GREETER == wayland ]]; then
            echo "DisplayServer=${GREETER}"
        fi
        if [[ $GREETER == wayland ]]; then
            echo
            echo "[Wayland]"
            echo "CompositorCommand=${COMPOSITOR}"
        fi
    } | as_root tee "$DROPIN" >/dev/null

    # Files loaded after the drop-in override it: later conf.d files and /etc/sddm.conf.
    local f later=() cur bkp
    for f in "$SDDM_CONF_DIR"/*.conf; do
        [[ -e $f && $f > $DROPIN ]] && later+=("$f")
    done
    [[ -f $SDDM_CONF ]] && later+=("$SDDM_CONF")

    for f in "${later[@]}"; do
        cur=$(ini_get "$f" Theme Current)
        if [[ -n $cur && $cur != "$THEME_NAME" ]]; then
            # One backup per file; a newer one replaces the older.
            bkp="${f}.silent-bak"
            as_root cp -p -- "$f" "$bkp"
            # Comment out Current= only inside [Theme].
            as_root sed -i '/^[[:space:]]*\[Theme\]/,/^[[:space:]]*\[/{s/^\([[:space:]]*Current[[:space:]]*=\)/# \1/}' "$f"
            ok "Disabled 'Current=${cur}' in '${f}' (backup: '${bkp}')."
        fi

        cur=$(ini_get "$f" General GreeterEnvironment)
        if [[ -n $cur && $cur != *"QML2_IMPORT_PATH=${THEME_DIR}/components"* ]]; then
            warn "'${f}' sets GreeterEnvironment=${cur}\n  which overrides the theme's. Add this to it, or the theme won't load:\n  ${cyan}${greeter_env}${reset}"
        fi
        cur=$(ini_get "$f" General InputMethod)
        if [[ -n $cur && $cur != qtvirtualkeyboard ]]; then
            warn "'${f}' sets InputMethod=${cur}; the virtual keyboard won't work."
        fi
        cur=$(ini_get "$f" General DisplayServer)
        if [[ -n $cur && ( $GREETER == x11 || $GREETER == wayland ) && $cur != "$GREETER" ]]; then
            warn "'${f}' sets DisplayServer=${cur}, which overrides --greeter=${GREETER}."
        fi
    done
}

# ---- sanity checks for the login screen itself --------------------------------
check_greeter_runtime () {
    if greeter_needs_xorg && ! command -v Xorg &>/dev/null; then
        warn "The login screen will run on X11, but Xorg isn't installed, so SDDM won't start.\n  Install 'xorg-server', or re-run with ${cyan}--greeter=wayland${reset}."
    fi
    if [[ $GREETER == wayland ]] && ! command -v "${COMPOSITOR%% *}" &>/dev/null; then
        warn "Wayland greeter selected but '${COMPOSITOR%% *}' isn't installed."
    fi
    if ! compgen -G "/usr/share/wayland-sessions/niri*.desktop" >/dev/null && command -v niri &>/dev/null; then
        warn "niri is installed but has no session file in /usr/share/wayland-sessions/, so SDDM won't list it."
    fi
}

check_display_manager () {
    command -v systemctl &>/dev/null || return 0
    local current=""
    if [[ -L $DM_LINK ]]; then
        current=$(basename "$(readlink -f "$DM_LINK")" .service)
    fi
    [[ $current == sddm ]] && return 0

    if (( ENABLE_SDDM )); then
        if [[ -n $current ]]; then
            info "Disabling '${current}' as display manager..."
            as_root systemctl disable "${current}.service"
        fi
        as_root systemctl enable sddm.service
        ok "SDDM will be the login screen from the next boot."
    elif [[ -n $current ]]; then
        warn "Your display manager is '${current}', not SDDM, so you won't see this theme.\n  Switch at next boot with: ${cyan}./install.sh --skip-deps --enable-sddm${reset}\n  (or: sudo systemctl disable ${current} && sudo systemctl enable sddm)"
    else
        warn "No display manager is enabled. Enable SDDM with: ${cyan}sudo systemctl enable sddm${reset}"
    fi
}

# Earlier versions of this script left timestamped backups; keep only the newest of each kind.
tidy_old_backups () {
    local -a old
    local f base newest
    # Config files: foo.conf.bak-YYYYmmdd-HHMMSS  ->  foo.conf.silent-bak
    for f in "$SDDM_CONF" "$SDDM_CONF_DIR"/*.conf; do
        mapfile -t old < <(compgen -G "${f}.bak-[0-9]*-[0-9]*" | sort)
        (( ${#old[@]} )) || continue
        newest=${old[-1]}
        [[ -e "${f}.silent-bak" ]] || as_root mv -- "$newest" "${f}.silent-bak"
        as_root rm -f -- "${old[@]}"
        info "Replaced ${#old[@]} old backup(s) of '${f}' with '${f}.silent-bak'."
    done
    # Theme copies: THEMES_DIR/silent.bak-*  ->  BACKUP_DIR/silent (update.sh's backup)
    base="${THEMES_DIR}/${THEME_NAME}.bak-"
    mapfile -t old < <(compgen -G "${base}[0-9]*-[0-9]*" | sort)
    if (( ${#old[@]} )); then
        newest=${old[-1]}
        if [[ ! -e "${BACKUP_DIR}/${THEME_NAME}" ]]; then
            as_root mkdir -p -- "$BACKUP_DIR"
            as_root mv -- "$newest" "${BACKUP_DIR}/${THEME_NAME}"
        fi
        as_root rm -rf -- "${old[@]}"
        info "Moved old theme backups out of '${THEMES_DIR}' (newest kept in '${BACKUP_DIR}/${THEME_NAME}')."
    fi
}

uninstall () {
    [[ -f $DROPIN ]] && { as_root rm -f -- "$DROPIN"; ok "Removed '${DROPIN}'."; }
    [[ -d $THEME_DIR ]] && { as_root rm -rf -- "$THEME_DIR"; ok "Removed '${THEME_DIR}'."; }
    [[ -d $BACKUP_DIR ]] && { as_root rm -rf -- "$BACKUP_DIR"; ok "Removed backups in '${BACKUP_DIR}'."; }
    # Re-enable the Current= lines this script commented out (files with a .silent-bak).
    local f
    for f in "$SDDM_CONF" "$SDDM_CONF_DIR"/*.conf; do
        [[ -f $f && -f "${f}.silent-bak" ]] || continue
        as_root sed -i '/^[[:space:]]*\[Theme\]/,/^[[:space:]]*\[/{s/^# \([[:space:]]*Current[[:space:]]*=\)/\1/}' "$f"
        as_root rm -f -- "${f}.silent-bak"
        ok "Re-enabled the previous theme setting in '${f}'."
    done
    if [[ $(ini_get "$SDDM_CONF" Theme Current) == "$THEME_NAME" ]]; then
        warn "'${SDDM_CONF}' still sets Current=${THEME_NAME} (from an older installer); edit it to pick another theme."
    fi
    info "Fonts in '${FONTS_DIR}/redhat*' were left in place."
}

if (( UNINSTALL )); then
    uninstall
    exit 0
fi

tidy_old_backups
resolve_greeter
(( SKIP_DEPS )) || install_dependencies
command -v sddm &>/dev/null || warn "'sddm' not found in PATH. The theme is installed but won't be used until SDDM is."
copy_files
(( SKIP_FONTS )) || copy_fonts
apply_theme
check_greeter_runtime
check_display_manager

echo
ok "Theme successfully installed!"
echo -e "Preview it with ${cyan}./test.sh --installed${reset}. After editing files in this repo, run ${cyan}./update.sh${reset}."
