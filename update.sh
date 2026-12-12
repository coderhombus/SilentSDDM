#!/usr/bin/env bash
# Sync this repo (your customized copy) to the installed theme that SDDM uses.
#   ./update.sh             show what would change, ask, then apply
#   ./update.sh -n          dry run: only show what would change
#   ./update.sh -y          apply without asking
#   ./update.sh --check     exit 0 if the installed theme matches this repo, 1 if not
#   ./update.sh --test      after updating, preview the installed theme with test.sh
#   ./update.sh --restore   swap the installed theme with the backup (run again to undo)
#   ./update.sh --no-backup don't back up the installed theme before changing it
# Files that exist only in the installed copy are deleted, so this repo is the
# single source of truth (SDDM's own theme.conf.user is always left alone).
# Before each change the installed theme is backed up to /var/backups/silent-sddm/silent;
# only the newest backup is kept.
set -euo pipefail

green='\033[0;32m'
red='\033[0;31m'
yellow='\033[0;33m'
cyan='\033[0;36m'
grey='\033[2;37m'
reset='\033[0m'

info () { echo -e "${grey}$*${reset}"; }
ok ()   { echo -e "${green}$*${reset}"; }
die ()  { echo -e "${red}[ERROR] $*${reset}" >&2; exit 1; }

SHPATH=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd) || die "Cannot resolve script directory."
: "${THEMES_DIR:=/usr/share/sddm/themes}"
# Kept outside THEMES_DIR so theme pickers don't list the backup as a second theme.
: "${BACKUP_DIR:=/var/backups/silent-sddm}"
DEST="${THEMES_DIR}/silent"
BACKUP="${BACKUP_DIR}/silent"

# Anything not needed by the greeter at runtime.
EXCLUDES=(
    /.git /.gitignore /.github
    /nix /flake.nix /flake.lock /default.nix '/result*'
    /install.sh /update.sh
    theme.conf.user          # written by SDDM/KCM in the installed copy; never touch it
    '*.swp' '*~' '.*.kate-swp' __pycache__/
)

MODE=apply ASSUME_YES=0 RUN_TEST=0 DO_BACKUP=1
for arg in "$@"; do
    case "$arg" in
        -n|--dry-run) MODE=dry ;;
        -y|--yes)     ASSUME_YES=1 ;;
        --check)      MODE=check ;;
        --test)       RUN_TEST=1 ;;
        --restore)    MODE=restore ;;
        --no-backup)  DO_BACKUP=0 ;;
        -h|--help)    sed -n '2,13p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) die "Unknown option: $arg (see --help)" ;;
    esac
done

[[ -f "$SHPATH/Main.qml" && -f "$SHPATH/metadata.desktop" ]] \
    || die "'$SHPATH' doesn't look like the SilentSDDM source tree."

if [[ $EUID -eq 0 ]]; then SUDO=(); else SUDO=(sudo); fi
as_root () { "${SUDO[@]}" "$@"; }

RSYNC=()
if command -v rsync &>/dev/null; then
    # shellcheck disable=SC2054 # the comma belongs to the --chmod value
    RSYNC=(rsync -rlpt --checksum --delete --chmod=go-w,go+rX)
    for e in "${EXCLUDES[@]}"; do RSYNC+=(--exclude="$e"); done
fi

# ---- list changes (runs as your user: the installed theme is world-readable) ----
list_changes () {
    local src=${1:-$SHPATH} dst=${2:-$DEST}
    if (( ${#RSYNC[@]} )); then
        # Keep only real changes: transfers (>), creations (c) and deletions (*).
        "${RSYNC[@]}" --dry-run --out-format='%i %n' "$src/" "$dst/" 2>/dev/null \
            | awk '/^\*deleting / { sub(/^\*deleting +/, ""); print "  delete   " $0; next }
                   /^[>c][fdLDS][^ ]* / && $2 != "./" {
                       kind = (substr($1, 3) ~ /^\++$/) ? "  new      " : "  changed  ";
                       sub(/^[^ ]+ /, ""); print kind $0 }'
    else
        [[ -d $dst ]] || { echo "  new      (whole theme)"; return; }
        local ex=() e
        for e in "${EXCLUDES[@]}"; do e=${e#/}; ex+=(-x "${e%/}"); done
        diff -rq "${ex[@]}" "$src" "$dst" 2>/dev/null \
            | sed -e "s|^Only in ${src}[/]*\(.*\): |  new      \1/|" \
                  -e "s|^Only in ${dst}[/]*\(.*\): |  delete   \1/|" \
                  -e "s|^Files ${src}/\(.*\) and .* differ|  changed  \1|" \
                  -e 's|^\(  [a-z]* *\)/|\1|' || true
    fi
}

apply_changes () {
    as_root mkdir -p -- "$DEST"
    if (( ${#RSYNC[@]} )); then
        as_root "${RSYNC[@]}" "$SHPATH/" "$DEST/"
    else
        # No rsync: rebuild the installed copy, keeping SDDM's theme.conf.user.
        local keep="" ex=() e
        [[ -f "$DEST/theme.conf.user" ]] && keep=$(mktemp) && cp -- "$DEST/theme.conf.user" "$keep"
        for e in "${EXCLUDES[@]}"; do e=${e#/}; ex+=(--exclude="${e%/}"); done
        as_root find "$DEST" -mindepth 1 -delete
        tar -C "$SHPATH" -cf - "${ex[@]}" . | as_root tar -C "$DEST" --no-same-owner -xf -
        [[ -n $keep ]] && as_root cp -- "$keep" "$DEST/theme.conf.user" && rm -f -- "$keep"
        as_root chmod -R go-w,go+rX -- "$DEST"
    fi
}

# Copy the installed theme to $BACKUP, replacing the previous backup (only the newest is kept).
backup_installed () {
    [[ -d $DEST ]] || return 0
    as_root mkdir -p -- "$BACKUP_DIR"
    as_root rm -rf -- "${BACKUP}.new"
    as_root cp -a -- "$DEST" "${BACKUP}.new"
    as_root rm -rf -- "$BACKUP"
    as_root mv -- "${BACKUP}.new" "$BACKUP"
    info "Backed up the previous theme to '${BACKUP}'."
}

# Swap installed theme and backup, so running --restore twice undoes it.
restore_backup () {
    [[ -d $BACKUP ]] || die "No backup in '${BACKUP}'."
    local changes
    changes=$(list_changes "$BACKUP" "$DEST")
    [[ -n $changes ]] || { ok "The installed theme already matches the backup."; exit 0; }
    echo -e "Restoring ${cyan}${BACKUP}${reset} (from $(date -r "$BACKUP" '+%F %R')) to ${cyan}${DEST}${reset}:"
    echo "$changes"
    if (( ! ASSUME_YES )); then
        [[ -t 0 ]] || die "Not a terminal; re-run with --yes to restore."
        read -rp "Restore? [y/N] " reply
        [[ $reply =~ ^[Yy] ]] || { info "Nothing changed."; exit 0; }
    fi
    as_root mv -- "$DEST" "${DEST}.swap"
    as_root mv -- "$BACKUP" "$DEST"
    as_root mv -- "${DEST}.swap" "$BACKUP"
    as_root touch -- "$BACKUP"
    ok "Restored. The theme you just replaced is now the backup; run --restore again to undo."
}

if [[ $MODE == restore ]]; then
    restore_backup
    exit 0
fi

changes=$(list_changes)

if [[ $MODE == check ]]; then
    [[ -z $changes ]] && exit 0
    exit 1
fi

if [[ -z $changes ]]; then
    ok "Installed theme in '${DEST}' is already up to date."
else
    if [[ -d $DEST ]]; then
        echo -e "Changes from ${cyan}${SHPATH}${reset} to ${cyan}${DEST}${reset}:"
        echo "$changes"
    else
        info "Fresh install: $(grep -c . <<<"$changes") files and folders to copy."
    fi
    if [[ $MODE == dry ]]; then
        exit 0
    fi
    if [[ -d $DEST && $ASSUME_YES -eq 0 ]]; then
        if [[ -t 0 ]]; then
            read -rp "Apply these changes? [y/N] " reply
            [[ $reply =~ ^[Yy] ]] || { info "Nothing changed."; exit 0; }
        else
            die "Not a terminal; re-run with --yes to apply."
        fi
    fi
    (( DO_BACKUP )) && backup_installed
    apply_changes
    ok "Theme updated. It takes effect the next time the login screen is shown (log out or reboot)."
    echo -e "${yellow}Don't restart sddm.service from inside your session: that ends the session.${reset}"
fi

if (( RUN_TEST )); then
    exec "$SHPATH/test.sh" --installed
fi
