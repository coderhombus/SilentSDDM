#!/usr/bin/env bash
# Save one frame of a background video as a PNG, for use as
# "animated-background-placeholder" (shown while the video loads).
#   ./extract_first_frame.sh <video>              frame 34 -> <video name>.png next to the video
#   ./extract_first_frame.sh -f 0 <video>         pick another frame (0 = the very first)
#   ./extract_first_frame.sh -o out.png <video>   choose the output file
#   ./extract_first_frame.sh -y <video>           overwrite an existing PNG
# Frame 34 is the default because many live wallpapers fade in from black.
set -euo pipefail

green='\033[0;32m'
red='\033[0;31m'
yellow='\033[0;33m'
cyan='\033[0;36m'
reset='\033[0m'

die () { echo -e "${red}[ERROR] $*${reset}" >&2; exit 1; }
usage () { sed -n '2,8p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; }

FRAME=34 OUT="" OVERWRITE=0
while getopts ":f:o:yh" opt; do
    case $opt in
        f) FRAME=$OPTARG ;;
        o) OUT=$OPTARG ;;
        y) OVERWRITE=1 ;;
        h) usage; exit 0 ;;
        :) die "-$OPTARG needs a value." ;;
        *) usage; die "Unknown option: -$OPTARG" ;;
    esac
done
shift $((OPTIND - 1))

(( $# == 1 )) || { usage; exit 1; }
VIDEO=$1
[[ -f $VIDEO ]] || die "No such file: '${VIDEO}'."
[[ $FRAME =~ ^[0-9]+$ ]] || die "-f must be a frame number (0 or more)."
command -v ffmpeg &>/dev/null || die "ffmpeg is needed. Install it with: ${cyan}sudo pacman -S ffmpeg${reset}"

# Default output: same folder and name as the video, only the last extension swapped.
[[ -n $OUT ]] || OUT="${VIDEO%.*}.png"
if [[ -e $OUT && $OVERWRITE -eq 0 ]]; then
    die "'${OUT}' already exists. Use -y to overwrite it."
fi

extract () {
    ffmpeg -hide_banner -loglevel error -y -i "$VIDEO" \
        -vf "select=eq(n\\,$1)" -frames:v 1 -update 1 "$OUT"
}

rm -f -- "$OUT"
extract "$FRAME" || die "ffmpeg failed on '${VIDEO}'."
if [[ ! -s $OUT ]]; then
    # The video has fewer frames than asked for: fall back to the first one.
    echo -e "${yellow}The video has no frame ${FRAME}; using frame 0 instead.${reset}"
    extract 0 || die "ffmpeg failed on '${VIDEO}'."
    [[ -s $OUT ]] || die "Couldn't extract a frame from '${VIDEO}'."
fi

echo -e "${green}Saved '${OUT}'.${reset}"
echo -e "Use it in your config with: ${cyan}animated-background-placeholder = $(basename -- "$OUT")${reset}"
