#!/bin/sh
# Run from an extracted, verified Hollywood release archive.
set -eu

fail() { printf '%s\n' "$*" >&2; exit 1; }

case $# in
    0) mode=install ;;
    1) case $1 in
        --setup-path) mode=setup_path ;;
        --uninstall) mode=uninstall ;;
        *) fail "Usage: $0 [--setup-path|--uninstall]" ;;
    esac ;;
    *) fail "Usage: $0 [--setup-path|--uninstall]" ;;
esac

[ "$(id -u)" != 0 ] || fail 'Run this installer as your regular user.'
case $HOME in /*) ;; *) fail 'HOME must be an absolute directory.' ;; esac
home=$(CDPATH='' cd -P "$HOME" && pwd -P)
data=$home/.local/share
app=$data/hollywood-cli
binary=$app/hollywood
marker=$app/.managed-by-hollywood-cli
lock=$data/.hollywood-cli-install-lock
profile_log=$app/.shell-profiles
path_line='case ":$PATH:" in *":$HOME/.local/bin:"*) ;; *) export PATH="${PATH:+$PATH:}$HOME/.local/bin" ;; esac # Hollywood CLI managed PATH'

owns_link() {
    [ -L "$1" ] && [ "$(readlink "$1")" = "$binary" ]
}

matrix_launcher='#!/bin/sh
# Hollywood CLI managed cmatrix launcher
exec "$HOME/.local/share/hollywood-cli/hollywood" --cmatrix "$@"'

owns_matrix_launcher() {
    [ -f "$1" ] && [ ! -L "$1" ] && [ "$(cat "$1")" = "$matrix_launcher" ]
}

install_matrix_launcher() {
    matrix_path=$bin_dir/rain
    if owns_matrix_launcher "$matrix_path"; then return 0; fi
    if command -v rain >/dev/null 2>&1 || [ -e "$matrix_path" ] || [ -L "$matrix_path" ]; then
        return 1
    fi
    (set -C; printf '%s\n' "$matrix_launcher" > "$matrix_path") || return 1
    chmod 755 "$matrix_path" || { rm -f "$matrix_path"; return 1; }
}

path_has_dir() {
    wanted=$1
    remaining=$PATH:
    while [ -n "$remaining" ]; do
        entry=${remaining%%:*}
        remaining=${remaining#*:}
        case $entry in
            "$wanted"|"$HOME/${wanted#"$home"/}") return 0 ;;
            /*)
                if [ -d "$entry" ] && [ "$(CDPATH='' cd -P "$entry" && pwd -P)" = "$wanted" ]; then
                    return 0
                fi ;;
        esac
    done
    return 1
}

resolves_to_bin() {
    case $1 in
        /*/"$2")
            [ "$(CDPATH='' cd -P "$(dirname "$1")" && pwd -P)" = "$bin_dir" ] ;;
        *) return 1 ;;
    esac
}

owns_install() {
    [ -d "$app" ] && [ ! -L "$app" ] && [ -f "$marker" ] &&
        [ ! -L "$marker" ] && [ "$(cat "$marker")" = 'Hollywood CLI installer v1' ]
}

check_profile() {
    [ ! -L "$1" ] || fail "The shell profile is a symlink: $1. Use the portable executable or update PATH yourself."
    [ ! -e "$1" ] || { [ -f "$1" ] && [ -r "$1" ] && [ -w "$1" ]; } ||
        fail "The shell profile is not a writable regular file: $1."
    if [ -s "$1" ] && [ "$(tail -c 1 "$1" | wc -l)" -eq 0 ]; then
        fail "Add a trailing newline to $1 before running --setup-path."
    fi
}

enable_profile() {
    profile=$1
    check_profile "$profile"
    if [ -f "$profile" ] && grep -Fqx "$path_line" "$profile"; then return; fi
    kind=existing
    profile_temp=$(mktemp "$home/.hollywood-profile.XXXXXXXX")
    if [ -e "$profile" ]; then
        cp -p "$profile" "$profile_temp"
    else
        kind=new
    fi
    printf '%s\n' "$path_line" >> "$profile_temp"
    # Record the edit first so uninstall can recover even if publication is interrupted.
    printf '%s|%s\n' "$kind" "$profile" >> "$profile_log"
    mv -f "$profile_temp" "$profile"
    profile_temp=
}

remove_profile_edits() {
    [ -f "$profile_log" ] || return 0
    [ ! -L "$profile_log" ] || fail 'The shell profile marker must be a regular file.'
    while IFS='|' read -r kind profile; do
        case $profile in
            "$home/.bashrc"|"$home/.bash_profile"|"$home/.bash_login"|"$home/.profile"|"$home/.zshrc") ;;
            *) fail 'An installer record refers to an unexpected shell profile.' ;;
        esac
        if [ -L "$profile" ] || [ ! -f "$profile" ] || ! grep -Fqx "$path_line" "$profile"; then continue; fi
        check_profile "$profile"
        profile_temp=$(mktemp "$home/.hollywood-profile.XXXXXXXX")
        cp -p "$profile" "$profile_temp"
        HOLLYWOOD_PATH_LINE=$path_line awk '$0 != ENVIRON["HOLLYWOOD_PATH_LINE"]' "$profile" > "$profile_temp"
        if [ "$kind" = new ] && [ ! -s "$profile_temp" ]; then
            rm "$profile" "$profile_temp"
        else
            mv -f "$profile_temp" "$profile"
        fi
        profile_temp=
    done < "$profile_log"
    rm "$profile_log"
}

if [ "$mode" != uninstall ]; then
    script=$0
    case $script in /*) ;; *) script=./$script ;; esac
    script_dir=$(CDPATH='' cd -P "$(dirname "$script")" && pwd -P)
    src=$script_dir/hollywood
    [ -f "$src" ] && [ -x "$src" ] || fail 'Extract the full archive first. Its hollywood executable is missing or cannot be executed.'
    version=$("$src" --version) || fail 'This executable could not run. Check the OS and architecture of the archive.'
    case $version in 'Hollywood CLI '[0-9]*) ;; *) fail 'The archive executable did not identify itself as Hollywood CLI.' ;; esac
    mkdir -p "$data"
else
    [ -d "$data" ] || exit 0
fi

# Reject redirects outside the selected user's home.
real_data=$(CDPATH='' cd -P "$data" && pwd -P)
case $real_data in "$home"/*) ;; *) fail 'The Hollywood data directory resolves outside your home.' ;; esac
mkdir "$lock" 2>/dev/null || fail 'Another install is active, or a previous install was interrupted. Inspect the install lock in ~/.local/share.'

temp=
profile_temp=
fresh=no
created_link=
cleanup() {
    status=$?
    trap - EXIT
    if [ -n "$temp" ]; then rm -f "$temp"; fi
    if [ -n "$profile_temp" ]; then rm -f "$profile_temp"; fi
    if [ "$fresh" = yes ]; then
        if [ -n "$created_link" ] && owns_link "$created_link"; then rm -f "$created_link"; fi
        rm -f "$binary" "$marker" "$app/.command-directory" "$app/uninstall.sh"
        rmdir "$app" 2>/dev/null || :
    fi
    rmdir "$lock" 2>/dev/null || :
    exit "$status"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
trap 'exit 129' HUP

if [ "$mode" = uninstall ]; then
    owns_install || fail 'No managed Hollywood installation was found.'
    IFS= read -r bin_dir < "$app/.command-directory" || fail 'The installation command directory could not be read.'
    case $bin_dir in "$home"/*) ;; *) fail 'The recorded command directory is outside your home.' ;; esac
    remove_profile_edits
    if [ -d "$bin_dir" ]; then
        [ "$(CDPATH='' cd -P "$bin_dir" && pwd -P)" = "$bin_dir" ] || fail 'The recorded command directory has moved.'
        for name in hollywood hollywood-cli; do
            if owns_link "$bin_dir/$name"; then rm "$bin_dir/$name"; fi
        done
        for name in rain krishna cmatrix; do
            if owns_matrix_launcher "$bin_dir/$name"; then rm "$bin_dir/$name"; fi
        done
    fi
    rm -f "$binary" "$marker" "$app/.command-directory" "$app/uninstall.sh"
    rmdir "$app" 2>/dev/null || :
    printf '%s\n' 'Hollywood CLI removed. Your configuration was preserved.'
    exit 0
fi

bin_dir=
if [ -e "$app" ] || [ -L "$app" ]; then
    owns_install || fail "An unmanaged directory or file already exists at $app."
    IFS= read -r bin_dir < "$app/.command-directory" || fail 'The installation command directory could not be read.'
    case $bin_dir in "$home"/*) ;; *) fail 'The recorded command directory is outside your home.' ;; esac
    [ -d "$bin_dir" ] && [ "$(CDPATH='' cd -P "$bin_dir" && pwd -P)" = "$bin_dir" ] ||
        fail 'The recorded command directory has moved.'
else
    for candidate in "$home/.local/bin" "$home/bin"; do
        if path_has_dir "$candidate"; then
            mkdir -p "$candidate"
            [ "$(CDPATH='' cd -P "$candidate" && pwd -P)" = "$candidate" ] && [ -w "$candidate" ] ||
                fail "Command directory is not a writable directory at $candidate."
            bin_dir=$candidate
            break
        fi
    done
fi

profile_one=
profile_two=
if [ -z "$bin_dir" ] || ! path_has_dir "$bin_dir"; then
    [ "$mode" = setup_path ] ||
        fail 'No supported Hollywood command directory is on PATH. Run ./install.sh --setup-path to enable it for Bash or Zsh, or run ./hollywood from the archive.'
    [ -z "$bin_dir" ] || [ "$bin_dir" = "$home/.local/bin" ] ||
        fail "Add $bin_dir back to PATH before reinstalling."
    shell=${SHELL:-}
    case ${shell##*/} in
        bash)
            profile_one=$home/.bashrc
            profile_two=$home/.profile
            for candidate in "$home/.bash_profile" "$home/.bash_login"; do
                if [ -e "$candidate" ] || [ -L "$candidate" ]; then profile_two=$candidate; break; fi
            done ;;
        zsh)
            case ${ZDOTDIR:-$HOME} in "$HOME"|"$home") ;; *) fail 'Use a standard Zsh profile in your home directory, or update PATH yourself.' ;; esac
            profile_one=$home/.zshrc ;;
        *) fail 'Automatic PATH setup is available for Bash and Zsh. Run ./hollywood for portable use.' ;;
    esac
    check_profile "$profile_one"
    if [ -n "$profile_two" ]; then check_profile "$profile_two"; fi
    bin_dir=$home/.local/bin
    mkdir -p "$bin_dir"
    [ "$(CDPATH='' cd -P "$bin_dir" && pwd -P)" = "$bin_dir" ] && [ -w "$bin_dir" ] ||
        fail "Command directory is not a writable directory at $bin_dir."
fi

command_name=
for name in hollywood hollywood-cli; do
    if owns_link "$bin_dir/$name" || { [ ! -e "$bin_dir/$name" ] && [ ! -L "$bin_dir/$name" ]; }; then
        found=$(command -v "$name" || :)
        if [ -z "$found" ] || resolves_to_bin "$found" "$name"; then
            command_name=$name
            break
        fi
    fi
done
[ -n "$command_name" ] || fail 'Both hollywood and hollywood-cli are already in use.'
link=$bin_dir/$command_name

if [ ! -d "$app" ]; then
    mkdir "$app"
    fresh=yes
    printf '%s\n' 'Hollywood CLI installer v1' > "$marker"
    printf '%s\n' "$bin_dir" > "$app/.command-directory"
fi
[ ! -L "$profile_log" ] && { [ ! -e "$profile_log" ] || [ -f "$profile_log" ]; } ||
    fail 'The shell profile marker must be a regular file.'
temp=$(mktemp "$app/.hollywood.XXXXXXXX")
cp "$src" "$temp"
chmod 755 "$temp"
[ "$("$temp" --version)" = "$version" ] || fail 'The staged executable failed its version check.'
[ ! -d "$binary" ] && [ ! -L "$binary" ] || fail 'The destination executable has been replaced with a directory or symlink.'
# A link to a missing file can safely exist for the short duration of a fresh install.
if ! owns_link "$link"; then
    ln -s "$binary" "$link" || fail "Could not install command at $link."
    created_link=$link
fi
if ! mv -f "$temp" "$binary"; then
    if [ -n "$created_link" ] && owns_link "$created_link"; then rm "$created_link"; fi
    fail 'Could not replace the application executable.'
fi
temp=
fresh=no
temp=$(mktemp "$app/.hollywood.XXXXXXXX")
cp "$script_dir/install.sh" "$temp"
chmod 755 "$temp"
[ ! -d "$app/uninstall.sh" ] && [ ! -L "$app/uninstall.sh" ] ||
    fail 'The destination uninstall script is a directory or symlink.'
mv -f "$temp" "$app/uninstall.sh"
temp=
if [ -n "$profile_one" ]; then
    enable_profile "$profile_one"
    if [ -n "$profile_two" ]; then enable_profile "$profile_two"; fi
fi
printf 'Installed %s. Open a new terminal and type %s.\n' "$version" "$command_name"
if install_matrix_launcher; then
    for name in krishna cmatrix; do
        if owns_matrix_launcher "$bin_dir/$name"; then rm "$bin_dir/$name"; fi
    done
    printf '%s\n' 'Type rain for full-window digital rain.'
else
    printf 'For digital rain, type %s --cmatrix.\n' "$command_name"
fi
