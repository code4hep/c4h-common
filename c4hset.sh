# Sets up the c4h commands (c4hinit, c4henv, c4hbuild, c4htest) from this
# directory in bash, analogous to cmsset_default.sh:
#   . <c4h-common>/c4hset.sh
# Sourcing a local clone after the installed copy (e.g. in ~/.bashrc) makes the
# clone's commands take precedence.
C4H_COMMON=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
export C4H_COMMON
export PATH=$C4H_COMMON/bin:$PATH

# c4henv is a shell function because it changes the environment of the shell.
# Usage: c4henv [--build-tree]
#   --build-tree  also put the area's build trees first, so that the freshly
#                 built libraries and plugins are used instead of the installed ones
c4henv() {
    local commands
    commands=$("$C4H_COMMON/bin/c4hruntime" --sh "$@") && eval "$commands"
}
