# Roc Probability Distributions

This package is a PRNG-agnostic probability distribution package, so you can generate random samples from various popular probability distributions from a simple uniform generator.

By PRNG-agnostic, we mean that any PRNG backend package you wish to use should be compatible, so long as you can wrap its ‘state’ (seed, generator, etc.) into the provided `RandomState` abstraction.

## Roadmap

Plans for distributions implementations:

- [  ] Bernouilli
- [  ] Binomial
- [  ] Poisson
- [  ] Exponential
- [  ] Gaussian
- [  ] Bounded uniform
- [  ] Uniform weighted choice

## AI Usage

AI was used to generate specific tests over distribution coverage (ensuring distributions are truly respecting their pdf), library compatibility (respecting the ‘agostic’ part of this library) and benchmarks (we don't want something slow).
