# shellcheck shell=bash
# Functions shared by the c4h commands; sourced by them, not executed.

SPACK_ROOT=${SPACK_ROOT:-/opt/spack}
# shellcheck disable=SC2034  # used by the commands
C4H_RELEASE_ENV=code4hep_env
c4h_lib=$(dirname "${BASH_SOURCE[0]}")

# Spack writes to its bootstrap store whenever it runs clingo (concretization,
# installation). If the configured store is not writable (e.g. a release on
# CVMFS), the default store in the user's cache directory is used instead.
c4h_spack_args=()
_c4h_bootstrap_root=$(sed -n 's/^ *root: *//p' "$SPACK_ROOT/etc/spack/bootstrap.yaml" 2> /dev/null || true)
if [ -n "$_c4h_bootstrap_root" ] && [ ! -w "$_c4h_bootstrap_root" ]; then
    # $user_cache_path is expanded by Spack
    # shellcheck disable=SC2016
    c4h_spack_args=(-c 'bootstrap:root:$user_cache_path/bootstrap')
fi

c4h_spack() {
    "$SPACK_ROOT/bin/spack" "${c4h_spack_args[@]}" "$@"
}

# Prints the development area containing the given directory (default: $PWD),
# i.e. the nearest directory with a .c4harea file; fails outside of areas.
c4h_find_area() {
    local dir=${1:-$PWD}
    while [ "$dir" != / ]; do
        if [ -e "$dir/.c4harea" ]; then
            echo "$dir"
            return
        fi
        dir=$(dirname "$dir")
    done
    return 1
}

# Prints the area to work on: the one containing $PWD, else the one whose
# environment c4henv set up ($C4H_AREA).
c4h_current_area() {
    if c4h_find_area; then
        return
    fi
    if [ -n "${C4H_AREA:-}" ]; then
        echo "$C4H_AREA"
        return
    fi
    echo "${0##*/}: not in a development area, and c4henv was not run in one" >&2
    return 1
}

# .c4harea lists the area's developed packages, one per line:
# <Spack package name> <tab> <source directory>

# Prints the Spack names of the area's developed packages, one per line.
c4h_area_packages() {
    cut -f1 "$1/.c4harea"
}

# Prints the source directories of the area's developed packages, one per line.
c4h_area_sources() {
    cut -f2 "$1/.c4harea"
}

# .c4hbuildtypes lists the packages built with a non-default build type, one per
# line: <Spack package name> <tab> <build type>

# Derives the concrete specs of area $1 (its spack.lock) from the release's, with
# the area's developed packages and build types applied (see apply_area.py). On
# failure, the previous spack.lock is restored.
c4h_apply_area() {
    local area=$1 pkg value args=()
    cp "$area/spack.lock" "$area/.spack/spack.lock.previous"
    cp "$SPACK_ROOT/var/spack/environments/$C4H_RELEASE_ENV/spack.lock" "$area/spack.lock"
    chmod u+w "$area/spack.lock"
    while IFS=$'\t' read -r pkg value; do
        args+=("develop:$pkg=$value")
    done < "$area/.c4harea"
    if [ -e "$area/.c4hbuildtypes" ]; then
        while IFS=$'\t' read -r pkg value; do
            args+=("build_type:$pkg=$value")
        done < "$area/.c4hbuildtypes"
    fi
    if ! c4h_spack -e "$area" python "$c4h_lib/apply_area.py" "${args[@]}" > /dev/null; then
        mv "$area/.spack/spack.lock.previous" "$area/spack.lock"
        return 1
    fi
}

# Prints the source directory of developed package $2 of area $1; fails if the
# area does not develop it.
c4h_package_source() {
    awk -F'\t' -v pkg="$2" '$1 == pkg {print $2; found = 1} END {exit !found}' "$1/.c4harea"
}

# Parses the options of c4hformat and c4htidy into c4h_check, c4h_all, c4h_base
# and c4h_lint_pkgs (default: the developed packages of area $1); fails on
# invalid options.
# shellcheck disable=SC2034  # the variables are used by the commands
c4h_lint_options() {
    local area=$1
    shift
    c4h_check=
    c4h_all=
    c4h_base=
    c4h_lint_pkgs=()
    while [ $# -gt 0 ]; do
        case $1 in
            --check) c4h_check=1; shift ;;
            --all) c4h_all=1; shift ;;
            --base) [ $# -ge 2 ] || return 1; c4h_base=$2; shift 2 ;;
            -p) [ $# -ge 2 ] || return 1; c4h_lint_pkgs+=("${2,,}"); shift 2 ;;
            *) return 1 ;;
        esac
    done
    [ -z "$c4h_all" ] || [ -z "$c4h_base" ] || return 1
    if [ ${#c4h_lint_pkgs[@]} -eq 0 ]; then
        mapfile -t c4h_lint_pkgs < <(c4h_area_packages "$area")
    fi
}

# Prints the C++ files to process in the git repository $1, relative to it,
# whose names match the extended regular expression $2: all tracked files with
# --all, else the files that differ from the merge base with the base branch
# (committed, uncommitted and untracked). The base branch is --base, else the
# default branch of the package's own repository: remote upstream if there is
# one (clones of a fork), else origin.
c4h_lint_files() {
    local src=$1 pattern=$2 base=$c4h_base remote merge_base=
    if [ -z "$c4h_all" ]; then
        if [ -z "$base" ]; then
            remote=origin
            if git -C "$src" remote get-url upstream > /dev/null 2>&1; then
                remote=upstream
            fi
            base=$(git -C "$src" symbolic-ref -q --short "refs/remotes/$remote/HEAD" || echo "$remote/main")
        fi
        if ! merge_base=$(git -C "$src" merge-base HEAD "$base" 2> /dev/null); then
            echo "${0##*/}: no common history with $base in $src; fetch it, or use --base or --all" >&2
            return 1
        fi
        echo "${0##*/}: files changed relative to $base in $src" >&2
    fi
    {
        if [ -n "$merge_base" ]; then
            git -C "$src" diff --name-only --diff-filter=d "$merge_base"
            git -C "$src" ls-files --others --exclude-standard
        else
            git -C "$src" ls-files
        fi
    } | { grep -E "$pattern" || true; } | sort -u
}
