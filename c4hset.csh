# Sets up the c4h commands (c4hinit, c4henv, c4hbuild, c4htest) from a
# c4h-common directory in tcsh. csh cannot determine the location of a sourced
# file, so the directory is passed as an argument:
#   source <c4h-common>/c4hset.csh <c4h-common>
# Sourcing a local clone after the installed copy (e.g. in ~/.tcshrc) makes the
# clone's commands take precedence.
if ( $#argv != 1 ) then
    echo "usage: source <c4h-common>/c4hset.csh <c4h-common>"
else
    setenv C4H_COMMON `cd "$1" && pwd`
    setenv PATH "${C4H_COMMON}/bin:${PATH}"
    # c4henv is an alias because it changes the environment of the shell.
    alias c4henv 'eval `$C4H_COMMON/bin/c4hruntime --csh \!*`'
endif
