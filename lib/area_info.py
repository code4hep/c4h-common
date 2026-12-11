# Run with "spack -e <area> python area_info.py <release environment directory>".
#
# Prints "<package> <prefix>" for the specs that the area builds itself, i.e.
# those that differ from the release's (the developed packages, the packages
# with a changed build type, and the packages depending on them). Their
# prefixes are in the area's install tree, whether they have been built yet or
# not.
import sys

import spack.environment

release = spack.environment.Environment(sys.argv[1])
release_hashes = {spec.dag_hash() for spec in release.all_specs_generator()}
for spec in spack.environment.active_environment().all_specs_generator():
    if spec.dag_hash() not in release_hashes:
        print(spec.name, spec.prefix)
