# Roc Probability Distributions

This package is a PRNG-agnostic probability distribution package, so you can generate random samples from various popular probability distributions from a simple uniform generator.

By PRNG-agnostic, we mean that any PRNG backend package you wish to use should be compatible, so long as you can wrap its ‘state’ (seed, generator, etc.) into the provided `RandomState` abstraction.
From this package's perspective, all the backend needs to do is implement a generator function for random `U64` (from which we derive everything else).

## Roadmap

Plans for distributions implementations:

- [x] Bernouilli
- [x] Binomial
- [ ] Poisson
- [ ] Exponential
- [ ] Gaussian
- [x] Geometric
- [x] Uniform [0, 1)
- [x] Bounded uniform [a, b)
- [x] Bounded integer [a, b)
- [ ] Uniform weighted choice

**Note:** A few backend for PRNG already implement a few basic distributions such as uniform and bounded uniform. However, as part of the agnostic property of this package, we only assume a _good_ base PRNG generator for `U64` numbers, and nothing else.

## Examples

- `examples/roc_prng.roc` wraps roc-prng (SplitMix64).
- `examples/roc_random.roc` wraps roc-random (PCG).

Each example draws one sample from every distribution. Run one with `roc run examples/roc_prng.roc`.

## Benchmarks

`just bench` builds `benchmarks/main.roc` with `--opt=speed` and reports the per-draw time of each distribution. It also measures the raw PRNG step and, for comparison, the backend's own `bool` and bounded integer draws.

The harness draws 10 million values three times and keeps the fastest round. It prints a checksum so the optimizer cannot drop the loops. Distribution parameters are constants, so the timings show steady-state cost, not one-off argument checks.

Sample results from an Apple M1 Pro with Roc 0.1.0:

| Operation | ns/draw |
| --- | ---: |
| Raw PRNG step | 1.1 |
| Backend `bool` | 0.8 |
| Backend `u64_below(10)` | 1.1 |
| `u64` wrapper | 1.1 |
| `uniform` | 1.1 |
| `bounded_uniform` | 1.1 |
| `bounded_integer`, range `[0, 10)` | 1.1 |
| `bounded_integer`, range just above 2^63 | 9.8 |
| `bernouilli`, p = 0.5 | 1.3 |
| `binomial`, p = 0.5, n = 10 | 6.1 |
| `geometric`, p = 0.5 | 13.1 |
| `geometric_exact`, p = 0.5 | 8.8 |

The `u64`, `uniform`, `bounded_uniform`, and `bounded_integer` calls cost the same as one raw PRNG step within noise. `bernouilli` costs about 0.5 ns/draw more than the backend's own `bool`. A range that rejects about half of all draws costs about 9x more, which matches the backend's `u64_below` for the same range. That cost comes from rejection sampling, not from this package's abstractions. `binomial` runs ten Bernoulli trials per draw. `geometric` evaluates two logarithms. `geometric_exact` averages two Bernoulli trials at p = 0.5.

Rerun `just bench` on your machine. Timings below roughly 0.2 ns/draw are noise.

## AI Usage

AI was used to generate specific tests over distribution coverage (ensuring distributions are truly respecting their pdf), library compatibility (respecting the ‘agostic’ part of this library), examples and benchmarks (we don't want something slow).

The core of the package is handwritten (exception: the `Log` module was AI-generated based on a well-used algorithm until a proper logarithm functionality can be used).
