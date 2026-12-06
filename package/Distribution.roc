## Probability distributions over a wrapped random state.
##
## Every distribution consumes a `RandomState` and returns the sample with the
## next state. All randomness comes from the backend's U64 stream. Distributions
## use the inverse CDF where practical.
##
## Try-returning functions report:
## - `InvalidProbability`: the probability is NaN or outside [0, 1].
## - `InvalidBounds`: the bounds are NaN, infinite, inverted, or too wide.
## - `InvalidTrialsNumber`: binomial was called with n = 0.
## - `MaxRecursion`: bounded_integer rejected 1000 draws in a row.
## - `ComputationError`: the geometric result does not fit in U64.

import RandomState
import Log

## Namespace for the distribution functions.
Distribution(state) :: {}.{

	## One raw U64 draw from the backend.
	u64 : RandomState(state) -> (U64, RandomState(state))
	u64 = |rng| {
		{ value: random_u64, state: next_state } = rng.next()
		(random_u64, next_state)
	}

	## Uniform distribution [0, 1)
	## Uses the top 53 bits of a random U64 and generates a uniform grid of step 2^(-53).
	uniform : RandomState(state) -> (F64, RandomState(state))
	uniform = |rng| {
		(random_u64, next_state) = u64(rng)
		random_f64 = u64_to_f64(random_u64)
		(random_f64, next_state)
	}

	## Uniform F64 in [min(a, b), max(a, b)).
	## Bounds must be finite and their difference must be finite.
	bounded_uniform : RandomState(state), (F64, F64) -> Try((F64, RandomState(state)), [InvalidBounds])
	bounded_uniform = |rng, (a, b)| {
		if F64.is_nan(a)
			or F64.is_nan(b)
			or F64.is_infinite(a)
			or F64.is_infinite(b)
			or a > b
			or F64.is_infinite(b - a) {
			return Err(InvalidBounds)
		}
		(random_f64, next_state) = uniform(rng)
		rescaled_f64 = a + (b - a) * random_f64
		Ok((rescaled_f64, next_state))
	}

	## Uniform U64 in [a, b).
	## Rejects a >= b and gives up after 1000 rejected draws.
	bounded_integer : RandomState(state), (U64, U64) -> Try((U64, RandomState(state)), [InvalidBounds, MaxRecursion])
	bounded_integer = |rng, (a, b)| {
		if a >= b {
			return Err(InvalidBounds)
		}

		# Map the full U64 range into [0, range) with rejection sampling.
		range = b - a
		u64_range = U64.to_u128(range)
		u64_count = U64.to_u128(U64.highest) + 1
		limit = u64_count - (u64_count % u64_range)
		recursion_limit = 1000

		helper = |r, counter| {
			if counter > recursion_limit {
				return Err(MaxRecursion)
			}
			(value, next_state) = u64(r)
			if U64.to_u128(value) < limit {
				Ok((a + (value % range), next_state))
			} else {
				helper(next_state, counter + 1)
			}
		}
		helper(rng, 0)
	}

	## True with probability p. p must be in [0, 1].
	bernouilli : RandomState(state), F64 -> Try((Bool, RandomState(state)), [InvalidProbability])
	bernouilli = |rng, p| {
		if is_invalid_probability(p) {
			return Err(InvalidProbability)
		}
		# U128 threshold to ensure 2^64 can be represented
		threshold = F64.to_u128_wrap(p * F64.pow(2.0, 64.0))
		(value_u64, next_state) = u64(rng)
		acceptance = U64.to_u128(value_u64) < threshold
		Ok((acceptance, next_state))
	}

	## Number of successes in n independent Bernoulli(p) trials.
	## n must be at least 1.
	binomial : RandomState(state), (F64, U64) -> Try((U64, RandomState(state)), [InvalidProbability, InvalidTrialsNumber])
	binomial = |rng, (p, n)| {
		if is_invalid_probability(p) {
			return Err(InvalidProbability)
		}
		if n == 0 {
			return Err(InvalidTrialsNumber)
		}

		helper = |successes, remaining, r| {
			if remaining == 0 {
				Ok((successes, r))
			} else {
				(success, next_r) = bernouilli(r, p)?
				next_successes = if success {
					successes + 1
				} else {
					successes
				}
				helper(next_successes, remaining - 1, next_r)
			}
		}
		helper(0, n, rng)
	}

	## Geometric distribution, with support starting at 1.
	## Number of trials until the first success.
	## Uses the inverse CDF: if F(x) = U, then x = floor(ln(1 - U) / ln(1 - p)) + 1.
	## Rejects p = 0 because x would be infinite.
	geometric : RandomState(state), F64 -> Try((U64, RandomState(state)), [InvalidProbability, ComputationError])
	geometric = |rng, p| {
		if is_invalid_probability(p) or p == 0 {
			return Err(InvalidProbability)
		}
		if p == 1.0 {
			return Ok((1, rng))
		}

		(unif, next_rng) = uniform(rng)
		inverse_cdf_val = (Log.ln(1.0 - unif) / Log.ln(1.0 - p))
		inverse_cdf_floored = inverse_cdf_val |> F64.floor_to_u64_try ? |_| ComputationError
		if inverse_cdf_floored == U64.highest {
			Err(ComputationError)
		} else {
			Ok((inverse_cdf_floored + 1, next_rng))
		}
	}

	## Exact geometric sample using Bernoulli trials.
	## Number of trials until the first success, starting at 1.
	## Rejects p = 0. Average cost is 1/p draws.
	geometric_exact : RandomState(state), F64 -> Try((U64, RandomState(state)), [InvalidProbability])
	geometric_exact = |rng, p| {
		if is_invalid_probability(p) or p == 0.0 {
			return Err(InvalidProbability)
		}

		helper = |count, r| {
			(is_success, new_r) = bernouilli(r, p)?

			if is_success {
				Ok((count, new_r))
			} else {
				helper(count + 1, new_r)
			}
		}
		helper(1, rng)
	}
}

## Use 53 most signifiant bits for F64 precision between [0, 1)
u64_to_f64 = |x| {
	shifted = U64.shr_zf_wrap(x, 11)
	U64.to_f64(shifted) * F64.pow(2.0, -53.0)
}

## Checks that a probability is valid and between [0, 1]
is_invalid_probability = |p| {
	F64.is_nan(p) or p < 0.0 or p > 1.0
}
