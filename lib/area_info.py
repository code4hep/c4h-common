# Run with "spack -e <area> python area_info.py".
#
# Prints "<package> <prefix>" for the specs that the area builds itself: the
# developed packages and the packages depending on them. Their prefixes are in
# the area's install tree, whether they have been built yet or not.
import spack.environment
import spack.traverse

env = spack.environment.active_environment()
developed = [s for s in env.all_specs_generator() if "dev_path" in s.variants]
for spec in spack.traverse.traverse_nodes(developed, direction="parents"):
    print(spec.name, spec.prefix)
