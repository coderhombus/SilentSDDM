#!/usr/bin/env bash
# Set the avatar SDDM shows for a user.
#   ./change_avatar.sh <image>                 for you (the user who ran the script)
#   ./change_avatar.sh <username> <image>      for another user
#   ./change_avatar.sh --restore [username]    put back the previous avatar
#   --size N                                    output size in pixels (default 256)
# The image is auto-rotated, centre-cropped to a square, resized and saved as PNG to
# <FacesDir>/<username>.face.icon (FacesDir comes from your SDDM config, default
# /usr/share/sddm/faces). Only the newest previous avatar is kept, as <username>.face.icon.bkp.
set -euo pipefail

green='\033[0;32m'
red='\033[0;31m'
cyan='\033[0;36m'
grey='\033[2;37m'
reset='\033[0m'

ok ()  { echo -e "${green}$*${reset}"; }
die () { echo -e "${red}[ERROR] $*${reset}" >&2; exit 1; }
usage () { sed -n '2,9p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; }

: "${SDDM_CONF:=/etc/sddm.conf}"
: "${SDDM_CONF_DIR:=/etc/sddm.conf.d}"
: "${SDDM_SYS_CONF_DIR:=/usr/lib/sddm/sddm.conf.d}"

SIZE=256 RESTORE=0 ARGS=()
while (( $# )); do
    case "$1" in
        --restore) RESTORE=1 ;;
        --size)    shift; SIZE=${1:-} ;;
        --size=*)  SIZE=${1#*=} ;;
        -h|--help) usage; exit 0 ;;
        -*)        usage; die "Unknown option: $1" ;;
        *)         ARGS+=("$1") ;;
    esac
    shift
done
if ! [[ $SIZE =~ ^[0-9]+$ ]] || (( SIZE < 32 || SIZE > 2048 )); then
    die "--size must be a number between 32 and 2048."
fi

# Default user: the person who ran the script, even through sudo.
DEFAULT_USER=${SUDO_USER:-${USER:-$(id -un)}}
if (( RESTORE )); then
    (( ${#ARGS[@]} <= 1 )) || { usage; exit 1; }
    USERNAME=${ARGS[0]:-$DEFAULT_USER}
    IMAGE=""
else
    case ${#ARGS[@]} in
        1) USERNAME=$DEFAULT_USER; IMAGE=${ARGS[0]} ;;
        2) USERNAME=${ARGS[0]};    IMAGE=${ARGS[1]} ;;
        *) usage; exit 1 ;;
    esac
fi

id -- "$USERNAME" &>/dev/null || die "User '${USERNAME}' not found."

if [[ $EUID -eq 0 ]]; then SUDO=(); else SUDO=(sudo); fi
as_root () { "${SUDO[@]}" "$@"; }

# FacesDir as SDDM resolves it (later config files win).
if [[ -z ${FACES_DIR:-} ]]; then
    for f in "$SDDM_SYS_CONF_DIR"/*.conf "$SDDM_CONF_DIR"/*.conf "$SDDM_CONF"; do
        [[ -r $f ]] || continue
        v=$(awk '/^[[:space:]]*\[/ { t = ($0 == "[Theme]"); next }
                 t && /^[[:space:]]*FacesDir[[:space:]]*=/ { sub(/^[^=]*=[[:space:]]*/, ""); v = $0 }
                 END { print v }' "$f")
        [[ -n $v ]] && FACES_DIR=$v
    done
fi
: "${FACES_DIR:=/usr/share/sddm/faces}"
FACE="${FACES_DIR}/${USERNAME}.face.icon"

if (( RESTORE )); then
    [[ -f "${FACE}.bkp" ]] || die "No previous avatar saved for '${USERNAME}' ('${FACE}.bkp')."
    as_root mv -f -- "${FACE}.bkp" "$FACE"
    ok "Restored the previous avatar for '${USERNAME}'."
    exit 0
fi

[[ -f $IMAGE && -r $IMAGE ]] || die "Can't read image '${IMAGE}'."

# ImageMagick 7 ships "magick"; version 6 only has "convert".
if command -v magick &>/dev/null; then IM=(magick)
elif command -v convert &>/dev/null; then IM=(convert)
else die "ImageMagick is needed. Install it with: ${cyan}sudo pacman -S imagemagick${reset}"
fi

TMP=$(mktemp --suffix=.png)
trap 'rm -f -- "$TMP"' EXIT
# [0] = first frame of GIFs/multi-page files; ^ + extent = fill, then centre-crop to a square.
"${IM[@]}" "${IMAGE}[0]" -auto-orient -thumbnail "${SIZE}x${SIZE}^" \
    -gravity center -extent "${SIZE}x${SIZE}" "png:${TMP}" \
    || die "ImageMagick couldn't convert '${IMAGE}'. Is it an image?"

as_root mkdir -p -- "$FACES_DIR"
if [[ -f $FACE ]]; then
    as_root cp -f -- "$FACE" "${FACE}.bkp"     # only the newest backup is kept
    echo -e "${grey}Previous avatar saved as '${FACE}.bkp' (undo with --restore).${reset}"
fi
# SDDM's greeter runs as the 'sddm' user, so the file must be world-readable.
as_root install -m 644 -- "$TMP" "$FACE"

ok "Avatar updated for '${USERNAME}' (${SIZE}x${SIZE})."
echo -e "${grey}SDDM reads '${FACE}' before ~/.face.icon. It shows the next time the login screen appears.${reset}"
