# Roc Probability Distributions

This package is a PRNG-agnostic probability distribution package, so you can generate random samples from various popular probability distributions from a simple uniform generator.

By PRNG-agnostic, we mean that any PRNG backend package you wish to use should be compatible, so long as you can wrap its ‘state’ (seed, generator, etc.) into the provided `RandomState` abstraction.
From this package's perspective, all the backend needs to do is implement a generator function for random `U64` (from which we derive everything else).

## Roadmap

Plans for distributions implementations:

- [  ] Bernouilli
- [  ] Binomial
- [  ] Poisson
- [  ] Exponential
- [  ] Gaussian
- [  ] Uniform [0, 1)
- [  ] Bounded uniform [a, b)
- [  ] Uniform weighted choice

**Note:** A few backend for PRNG already implement a few basic distributions such as uniform and bounded uniform. However, as part of the agnostic property of this package, we only assume a _good_ base PRNG generator for `U64` numbers, and nothing else.

## AI Usage

AI was used to generate specific tests over distribution coverage (ensuring distributions are truly respecting their pdf), library compatibility (respecting the ‘agostic’ part of this library) and benchmarks (we don't want something slow).
