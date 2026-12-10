# c4h-common

Commands for developing Code4hep and related packages on top of an installed
Code4hep release (the `c4h-full` container image built by
[c4h-dist](https://github.com/code4hep/c4h-dist)), analogous to `cmsrel`,
`cmsenv` and `scram b`:

| Command | Purpose |
|---|---|
| `c4hinit <area> ...` | create a development area |
| `c4hbuild [...]` | build and install the area's packages (`spack install`) |
| `c4henv [--build-tree]` | set up the run-time environment in the current shell |
| `c4htest [...]` | run the tests of the area's packages (`ctest`) |
| `c4hformat [...]` | format the changed C++ files with `clang-format` |
| `c4htidy [...]` | apply `clang-tidy` fixes to the changed C++ files |

## Setup

The release images contain these commands; login shells (bash and tcsh) set them
up automatically.

The commands do not depend on the image version, so a local clone can be used
instead of the installed copy, e.g. to get changes before they reach a new image:

```bash
git clone https://github.com/code4hep/c4h-common.git
. c4h-common/c4hset.sh                             # bash
source c4h-common/c4hset.csh $PWD/c4h-common       # tcsh
```

Sourcing the clone's `c4hset` script after the installed one (e.g. in
`~/.bashrc` or `~/.tcshrc`) puts its commands first on `PATH`.

## Developing

```bash
c4hinit myarea --fork myuser
cd myarea
c4henv
c4hbuild -j 8
# c4henv again, if developing Stitched
c4htest
# edit sources in myarea/Code4hep, then
c4hbuild -j 8
c4htest
# before committing
c4hformat
c4htidy
```

After `c4henv`, `c4hbuild`, `c4htest`, `c4hformat` and `c4htidy` work from any
directory: they use the area containing the current directory, or else the one
set up by `c4henv`.

### c4hinit

```
c4hinit <area> [options] [--pkg <package> [options]]...
```

creates a development area, a Spack environment with the same configuration and
lock file as the release environment `code4hep_env`, in which the given packages
are built from local sources (`spack develop`). They keep their release
versions, so the release installation is used as a Spack upstream and only the
developed packages and the packages depending on them are built in the area.
The area is not built by `c4hinit`; use `c4hbuild`.

Instead of re-concretizing the environment, `c4hinit` applies the develop
entries to the concrete specs directly (`lib/apply_develop.py`), which gives the
same result in about a second. Spack does this by itself from version 1.1 on.

Packages are Spack package names (case-insensitive). Without `--pkg`, the area
develops `code4hep`. Each package is cloned from the git
repository of its Spack recipe into `<area>/<repository name>`. If the checkout
contains a `.git-blame-ignore-revs` file, `git blame` is configured to skip the
commits listed there (e.g. mass reformatting), as GitHub does. Options after a
`--pkg` apply to that package; options before the first `--pkg` apply to all
packages:

| Option | Meaning |
|---|---|
| `--fork <user>` | clone `<user>`'s fork as `origin`; the package's own repository becomes `upstream` |
| `--branch <ref>` | branch, tag or commit to check out (a branch of the fork, if any, else of `upstream`); default: the default branch |
| `--ssh` | use SSH (`git@github.com:...`) instead of HTTPS |
| `--remote <name>=<user>` | also add `<user>`'s fork as remote `<name>` (repeatable) |
| `--repo <url>` | clone `<url>` as `origin` instead of a GitHub repository |
| `--source <path>` | use an existing checkout instead of cloning (after `--pkg` only, without the options above) |

Examples:

```bash
# Code4hep from its code4hep repository
c4hinit area
# only Code4hep, from my fork over SSH, on a feature branch; a colleague's fork as remote
c4hinit area --ssh --pkg code4hep --fork myuser --branch my-feature --remote alice=alice
# Code4hep from an existing checkout, Stitched from my fork
c4hinit area --pkg code4hep --source ~/Code4hep --pkg stitched --fork myuser
# Code4hep and Stitched, both from my forks
c4hinit area --fork myuser --pkg code4hep --pkg stitched
```

### c4hbuild

```
c4hbuild [spack install options, e.g. -j N]
```

runs `spack install` in the area. Spack keeps the build trees of developed
packages, so rebuilds after editing are incremental. `<area>/build/<package>`
links to each package's build tree.

### c4henv

```
c4henv [--build-tree]
```

sets up the run-time environment in the current shell: for the development area
containing the current directory, or for the release outside of an area. It
loads the release's packages with `spack load` and sources Stitched's
`stitched_env.sh`. In an area, the area's own installations (of the developed
packages and those depending on them) come first. They need not exist yet:
before `c4hbuild`, the release's packages are used, and afterwards the area's,
without running `c4henv` again. It also sets `C4H_AREA`, and `CMSSW_SEARCH_PATH`
to the developed packages' sources (with `CMSSW_BASE` their common parent), so
that `edm::FileInPath` parameters are found from any working directory.
`--build-tree` additionally puts the build trees first, so that the freshly built
libraries and plugins are used without installing them.

`c4henv` is a shell function (bash) or alias (tcsh) evaluating the output of
`c4hruntime --sh|--csh`, which does the setup in bash and prints the resulting
environment changes in the shell's syntax, as `cmsenv` does with
`scram runtime`.

If `Stitched` is being developed locally, then `c4henv` should be called again
after `c4hbuild`, in order to load the local `stitched_env.sh`.

### c4htest

```
c4htest [-p <package>]... [ctest options]
```

runs `ctest --output-on-failure` in the build trees of the area's developed
packages (or only of those given with `-p`), in the area's run-time environment.

### c4hformat and c4htidy

```
c4hformat [--check] [--all | --base <ref>] [-p <package>]...
c4htidy [--check] [--all | --base <ref>] [-p <package>]...
```

format the C++ files of the area's developed packages with `clang-format`, or
apply the fixes of `clang-tidy` to them, using each package's `.clang-format` or
`.clang-tidy` (packages without one are skipped). `c4htidy` uses the
`compile_commands.json` of the build tree, so the area must have been built with
`c4hbuild`; it processes source files, and header files as part of the source
files including them if the `HeaderFilterRegex` of `.clang-tidy` selects them.

By default, only the files that differ from the merge base with the package's
base branch are processed, including uncommitted and untracked files. The base
branch is the default branch of the package's own repository: of remote
`upstream` if there is one (clones of a fork), else of `origin`. Fetch it to
compare to its latest state.

| Option | Meaning |
|---|---|
| `--check` | only check, without changing files: fail if a file needs formatting, or on any `clang-tidy` warning |
| `--all` | process all tracked files, e.g. after changing `.clang-format` or `.clang-tidy` |
| `--base <ref>` | compare to `<ref>` instead of the base branch |
| `-p <package>` | only this package (repeatable; default: all developed packages) |

## Read-only releases

Apart from Spack's caches in `$HOME/.spack`, nothing is written outside the
area, so the release installation may be read-only (e.g. on CVMFS). Spack also
needs a writable bootstrap store for concretizing and installing; if the
release's store is not writable, the commands use one in `$HOME/.spack`
automatically.
