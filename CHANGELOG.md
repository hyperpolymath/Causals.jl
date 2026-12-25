# Changelog

## 0.3.0

### Breaking changes

- `probability_of_necessity`, `probability_of_sufficiency` and `Causals.Counterfactuals.probability_of_necessity_and_sufficiency` return bounds `(lower, upper)` computed from the data. They used to return a fixed number. Pass `monotonic=true` for a single value.
- `natural_direct_effect` and `natural_indirect_effect` are computed from the data by Pearl's mediation formula, for a binary treatment and a discrete mediator. They used to return a fixed number.
- `counterfactual_query` takes the structural `equations` as a keyword and returns the counterfactual value. It used to return a fixed string.
- `reduce_uncertainty` needs at least two measurements and returns an updated 90% interval. It used to ignore its data.
- `predict_intervention_effect` returns `:no_effect` or `:possible_effect`. It used to return `:likely_increase` always.
- `causal_consensus` is not implemented: it is no longer exported and throws an error. It used to return a fixed verdict.
- The CUDA, Metal and ROCm extensions are no longer declared. They could not load.

### Fixed

- `granger_test` uses its `α` argument instead of always 0.05.
- `score_explanatory_depth` counts edges instead of nodes.
- README examples run and show the values the code returns.
- `LinearAlgebra` and `Statistics` have `[compat]` bounds.
