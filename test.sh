#!/usr/bin/env bash
# Preview the theme in a window with sddm-greeter's test mode.
#   ./test.sh                  preview this repo (your working copy)
#   ./test.sh --installed      preview the installed copy that SDDM actually uses
#   ./test.sh --config nord    preview with configs/nord.conf, without editing metadata.desktop
#   ./test.sh -d | --debug     show the greeter's output live instead of logging it
# Logging in is disabled in test mode, so the spinner after "login" never finishes.
set -uo pipefail

green='\033[0;32m'
red='\033[0;31m'
yellow='\033[0;33m'
cyan='\033[0;36m'
grey='\033[2;37m'
reset='\033[0m'

die () { echo -e "${red}[ERROR] $*${reset}" >&2; exit 1; }

SHPATH=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd) || die "Cannot resolve script directory."
: "${THEMES_DIR:=/usr/share/sddm/themes}"
INSTALLED="${THEMES_DIR}/silent"

THEME_DIR=$SHPATH DEBUG=0 CONFIG=""
while (( $# )); do
    case "$1" in
        debug|-debug|-d|--debug) DEBUG=1 ;;
        --installed) THEME_DIR=$INSTALLED ;;
        --config)    shift; CONFIG=${1:-} ; [[ -n $CONFIG ]] || die "--config needs a name, e.g. --config nord" ;;
        --config=*)  CONFIG=${1#*=} ;;
        -h|--help)   sed -n '2,7p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) die "Unknown option: $1 (see --help)" ;;
    esac
    shift
done

[[ -f "$THEME_DIR/metadata.desktop" ]] || die "No theme found in '${THEME_DIR}'. Run ./install.sh first."

# Prefer the Qt6 greeter; a plain "sddm-greeter" may be the Qt5 one, which can't load this theme.
GREETER=""
for g in sddm-greeter-qt6 sddm-greeter; do
    command -v "$g" &>/dev/null && { GREETER=$g; break; }
done
[[ -n $GREETER ]] || die "sddm-greeter-qt6 not found. Install SDDM first (./install.sh, or 'sudo pacman -S sddm')."
[[ $GREETER == sddm-greeter ]] && echo -e "${yellow}[WARNING] Using '${GREETER}', which may be built with Qt5; this theme needs Qt6.${reset}"

# Remind you when the installed theme is behind your working copy.
if [[ $THEME_DIR == "$SHPATH" && -d $INSTALLED && -x "$SHPATH/update.sh" ]]; then
    if ! THEMES_DIR=$THEMES_DIR "$SHPATH/update.sh" --check; then
        echo -e "${yellow}The installed theme differs from this repo; run ${cyan}./update.sh${yellow} to apply your changes.${reset}"
    fi
fi

TMP=""
# shellcheck disable=SC2329 # called by the EXIT trap
cleanup () { if [[ -n $TMP ]]; then rm -rf -- "$TMP"; fi; }
trap cleanup EXIT

# --config: preview another config in a throwaway copy so metadata.desktop stays untouched.
if [[ -n $CONFIG ]]; then
    CONFIG=${CONFIG#configs/}; CONFIG=${CONFIG%.conf}
    [[ -f "$THEME_DIR/configs/${CONFIG}.conf" ]] \
        || die "No 'configs/${CONFIG}.conf'. Available: $(find "$THEME_DIR/configs" -maxdepth 1 -name '*.conf' -printf '%f\n' | sed 's/\.conf$//' | sort | tr '\n' ' ')"
    TMP=$(mktemp -d)
    cp -r -- "$THEME_DIR/." "$TMP/"
    sed -i -e 's/^ConfigFile=/# ConfigFile=/' "$TMP/metadata.desktop"
    echo "ConfigFile=configs/${CONFIG}.conf" >> "$TMP/metadata.desktop"
    THEME_DIR=$TMP
fi

config_file=$(awk -F '=' '/^ConfigFile=/ { v = $2 } END { print v }' "$THEME_DIR/metadata.desktop")
echo -e "${green}Testing Silent theme${reset} from ${cyan}${THEME_DIR}${reset}"
echo -e "Config: ${cyan}${config_file:-<none>}${reset}"

# Run from the theme dir so relative paths resolve, whatever directory you called this from.
cd -- "$THEME_DIR" || die "Cannot enter '${THEME_DIR}'."
export QT_IM_MODULE=qtvirtualkeyboard
export QML2_IMPORT_PATH="$THEME_DIR/components/${QML2_IMPORT_PATH:+:$QML2_IMPORT_PATH}"

if (( DEBUG )); then
    "$GREETER" --test-mode --theme "$THEME_DIR"
    exit $?
fi

LOG=$(mktemp -t silent-sddm-test.XXXXXX.log)
echo -e "${grey}Close the window to finish. Greeter output goes to ${LOG}${reset}"
"$GREETER" --test-mode --theme "$THEME_DIR" >"$LOG" 2>&1
status=$?

# Surface QML problems instead of hiding them.
errors=$(grep -E 'qrc:|file://.*(Error|error|is not|Cannot|Unable)|ReferenceError|TypeError|module ".*" is not installed|Failed to|failed to load' "$LOG" | sort -u | head -n 20)
if [[ -n $errors ]]; then
    echo -e "\n${yellow}Problems reported by the greeter (full log: ${LOG}):${reset}"
    echo "$errors"
elif (( status != 0 )); then
    echo -e "\n${red}Greeter exited with status ${status}. Last lines of ${LOG}:${reset}"
    tail -n 15 "$LOG"
else
    rm -f -- "$LOG"
fi

if [[ ! -d $INSTALLED ]]; then
    echo -e "\n${yellow}[WARNING] Theme not installed.${reset} Run ${cyan}./install.sh${reset} to install and enable it."
fi
exit "$status"
