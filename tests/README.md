# Development tests

The Lua specifications run data-stage and runtime helper logic against small
mocked Factorio environments:

- `stacked_groups_spec.lua` covers the Krastorio 2 Spaced Out removed-tab
  startup regression, final-fixes repair, late tabs, missing source subgroups,
  preserved subgroup identities and unrelated rows, and idempotence.

- `create_stack_spec.lua` covers fail-closed cleanup when another mod removes a
  source prototype, and preservation of a stacked source changed from `item`
  to `module` before deferred final-fixes validation.
- `stacked_fuel_spec.lua` covers repository-derived stack densities, canonical
  and batch recipe validation, matching and mismatched residues, exact bundle
  reuse, current fuel properties, third-party conflicts, modern and legacy fuel
  categories, PlanetsLib's late-write guard through the public API and final
  fixes, and fail-closed behavior.
- `stacked_spoilage_spec.lua` covers copied spoil timers, matching stacked
  results, deterministic exact-count bundles, exact trigger repetition,
  probability and quality fields, partial-stack counts, idempotence, and
  unsupported spoil-result rejection.
- `stacked_weight_spec.lua` covers explicit and automatically calculated source
  weights, private weight-recipe isolation, represented recipe counts,
  third-party registrations, density changes, and source-stack-size limits.
- `space_age_stacks_spec.lua` covers Space Age and prototype guards, tiers,
  prototype types, and generated icon paths.
- `auto_unstack_spec.lua` covers exact quality/freshness transfer, capacity and
  transactional destination safety, event filters, and fail-closed metadata
  handling.

Run each `tests/*_spec.lua` file with Lua 5.2 or newer.

It can also be run without a locally installed Lua interpreter:

```text
npx --yes --package fengari-node-cli fengari tests/stacked_spoilage_spec.lua
```

The release builder excludes the `tests` directory from published mod archives.
