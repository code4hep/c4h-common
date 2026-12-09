# Run with "spack -e <area> python apply_develop.py <package>=<source dir>...".
#
# Marks the environment's concrete specs of the given packages as built from
# local sources (dev_path variant) and recomputes the hashes of the specs
# depending on them, without running the concretizer. This gives the same
# result as "spack concretize --force" after adding develop entries to an
# environment whose concrete specs satisfy them (the area keeps the release
# versions), but takes seconds instead of a full solve.
#
# This is what "spack develop" does by itself from Spack 1.1 on
# (Environment.apply_develop), written for Spack 1.0.
import sys

import spack.environment
import spack.traverse
import spack.variant

env = spack.environment.active_environment()
paths = dict(arg.split("=", 1) for arg in sys.argv[1:])

with env.write_transaction():
    developed = [s for s in env.all_specs_generator() if s.name in paths]
    for spec in developed:
        spec.variants.pop("dev_path", None)
        spec.variants["dev_path"] = spack.variant.SingleValuedVariant(
            "dev_path", paths[spec.name]
        )

    # Invalidate the hashes of the developed specs and all their dependents,
    # remembering the roots of the environment among them. The cached hashes are
    # cleared before _mark_root_concrete(), which keeps specs concrete whose
    # (old) hash is installed (only non-concrete specs get the package hash that
    # specs to be built carry), and again after it, because its check caches a
    # hash computed without the package hash.
    roots = []
    for spec in spack.traverse.traverse_nodes(developed, direction="parents"):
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
