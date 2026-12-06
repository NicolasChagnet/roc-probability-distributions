# Roc Probability Distributions

This package is a PRNG-agnostic probability distribution package, so you can generate random samples from various popular probability distributions from a simple uniform generator.

By PRNG-agnostic, we mean that any PRNG backend package you wish to use should be compatible, so long as you can wrap its ‘state’ (seed, generator, etc.) into the provided `RandomState` abstraction.
From this package's perspective, all the backend needs to do is implement a generator function for random `U64` (from which we derive everything else).

## Requirements

- Roc 0.1.0.
- A PRNG backend that can produce a `U64` stream. The examples use roc-prng (SplitMix64) and roc-random (PCG).

## Usage

Add the release bundle next to your backend in the app header:

```roc
app [main!] {
    pf: platform "https://github.com/roc-lang/basic-cli/releases/download/0.28.1/7brgwR8YUqfeGrkdfF1V4GPPN7DnP7ftqub9KcrTEZtr.tar.zst",
    prng: "https://github.com/niclas-ahden/roc-prng/releases/download/0.4.1/C3JpBYoPwC9SN5aweoh1Dux2K3iy4vfMTdAsWooE1HF5.tar.zst",
    wprng: "https://github.com/NicolasChagnet/roc-probability-distributions/releases/download/v0.1.0/<bundle-hash>.tar.zst",
}
```

Open the [v0.1.0 release](https://github.com/NicolasChagnet/roc-probability-distributions/releases/tag/v0.1.0), copy the `.tar.zst` asset URL, and replace `<bundle-hash>`. Roc requires the bundle filename to be its content hash, so keep the full hash in the URL. CI uploads the bundle as the `package-bundle` artifact on main and pull requests. The Release workflow uploads `release-bundle` and publishes the same file.

Wrap the backend once, then thread the returned state:

```roc
import pf.Stdout
import prng.Random as Prng
import wprng.Distribution
import wprng.RandomState

advance = |seed| {
    (value, next) = seed.step()
    { value, state: next }
}

main! = |_args| {
    rng0 = RandomState.from(Prng.seed(42), advance)
    (value, _) = Distribution.uniform(rng0)
    Stdout.line!("uniform: ${F64.to_str(value)}")
}
```

`examples/roc_prng.roc` and `examples/roc_random.roc` are complete runnable versions that draw from every distribution.

The API uses the inverse CDF where practical. `geometric` and `geometric_exact` return the number of trials until the first success, so their support starts at 1. `binomial` requires `n >= 1`. `bounded_uniform` requires finite bounds with a finite difference. `bounded_integer` gives up after 1000 rejected draws with `MaxRecursion`.

`wprng.Log` exposes `ln` and `log(base, x)` for F64. `ln` is within 1 ulp of the correctly rounded value. `log` divides two logarithms, so it can be a few ulp off.

## Roadmap

Planned distributions:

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

**Note:** A few backends already implement basic distributions such as uniform and bounded uniform. However, this package only assumes a _good_ base PRNG generator for `U64` numbers, and nothing else.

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

AI generated tests for distribution coverage (checking that samples follow their PDF), backend compatibility, examples, and benchmarks.

The core of the package is handwritten. The `Log` module was AI-generated from a well-known algorithm; replace it when Roc provides a built-in logarithm.

## License

Apache-2.0. See [LICENSE.md](LICENSE.md).
