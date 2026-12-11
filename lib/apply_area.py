# Run with
#   spack -e <area> python apply_area.py [develop:<package>=<source dir>]...
#                                        [build_type:<package>=<build type>]...
# on an area whose spack.lock is a copy of the release's.
#
# Applies the area's settings to the release's concrete specs, without running
# the concretizer: the developed packages get the dev_path variant (built from
# local sources), the given packages the build_type variant (e.g. debug
# symbols), and the hashes of these specs and of all specs depending on them
# are recomputed, so that exactly these are built in the area. For the develop
# entries, this gives the same result as "spack concretize --force" on an
# environment whose concrete specs satisfy them (the area keeps the release
# versions), but takes a second instead of a full solve; Spack 1.1's
# "spack develop" does the same by itself (Environment.apply_develop).
#
# Starting from the release's lock each time means that a package whose build
# type is set back to the default is again identical to the release's.
import sys

import spack.environment
import spack.traverse
import spack.variant

settings = {"develop": {}, "build_type": {}}
for arg in sys.argv[1:]:
    kind, setting = arg.split(":", 1)
    package, value = setting.split("=", 1)
    settings[kind][package] = value
variants = {"develop": "dev_path", "build_type": "build_type"}

env = spack.environment.active_environment()

with env.write_transaction():
    modified = []
    for spec in env.all_specs_generator():
        changed = False
        for kind, variant in variants.items():
            value = settings[kind].get(spec.name)
            if value is None:
                continue
            if kind == "build_type" and variant not in spec.variants:
                sys.exit(f"{spec.name} has no build_type variant (not a CMake package)")
            spec.variants.pop(variant, None)
            spec.variants[variant] = spack.variant.SingleValuedVariant(variant, value)
            changed = True
        if changed:
            modified.append(spec)

    # Invalidate the hashes of the modified specs and all their dependents,
    # remembering the roots of the environment among them. The cached hashes are
    # cleared before _mark_root_concrete(), which keeps specs concrete whose
    # (old) hash is installed (only non-concrete specs get the package hash that
    # specs to be built carry), and again after it, because its check caches a
    # hash computed without the package hash.
    roots = []
    for spec in spack.traverse.traverse_nodes(modified, direction="parents"):
        if spec.dag_hash() in env.specs_by_hash:
            roots.append((spec, spec.dag_hash()))
        spec.clear_caches()
        spec._mark_root_concrete(False)
        spec.clear_caches()

    for root, old_hash in roots:
        root._finalize_concretization()
        env.concretized_order[env.concretized_order.index(old_hash)] = root.dag_hash()
        del env.specs_by_hash[old_hash]
        env.specs_by_hash[root.dag_hash()] = root

    env.write()
