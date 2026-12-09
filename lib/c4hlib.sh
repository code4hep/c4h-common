# shellcheck shell=bash
# Functions shared by the c4h commands; sourced by them, not executed.

SPACK_ROOT=${SPACK_ROOT:-/opt/spack}
# shellcheck disable=SC2034  # used by the commands
C4H_RELEASE_ENV=code4hep_env

# Spack writes to its bootstrap store whenever it runs clingo (concretization,
# installation). If the configured store is not writable (e.g. a release on
# CVMFS), the default store in the user's cache directory is used instead.
c4h_spack_args=()
_c4h_bootstrap_root=$(sed -n 's/^ *root: *//p' "$SPACK_ROOT/etc/spack/bootstrap.yaml" 2>/dev/null)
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
