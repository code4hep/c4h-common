# Run with "spack -e <env> python release_info.py <package>...".
# Prints "<package> <version> <git URL>" for each package, with the version of
# the package in the environment's lock file and the git URL of its recipe.
import sys

import spack.environment
import spack.repo

specs = {s.name: s for s in spack.environment.active_environment().all_specs()}
for name in sys.argv[1:]:
    if name not in specs:
        sys.exit(f"c4hinit: {name} is not part of the release")
    git = getattr(spack.repo.PATH.get_pkg_class(name), "git", None) or ""
    print(name, specs[name].version, git)
