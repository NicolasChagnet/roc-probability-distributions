# Changelog

## 0.1.0 - 2026-12-06

Initial release.

- `RandomState` wrapper for any PRNG backend that produces `U64`.
- Distributions: `u64`, `uniform`, `bounded_uniform`, `bounded_integer`,
  `bernouilli`, `binomial`, `geometric`, and `geometric_exact`.
- `Log.ln` and `Log.log` for `F64`, tested against high-precision references.
- Tests for every distribution, examples for roc-prng and roc-random, and speed
  benchmarks.
