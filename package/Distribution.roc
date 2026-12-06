## Implementations of distributions based on the wrapped random state.
## All distributions are derived from generating random U64 integers.
## As much as possible, uses the inverse CDF to convert from uniform random variables to target distributions.

import RandomState

Distribution(state) :: {}.{

	## Direct unbounded integer distribution (passthrough of the PRNG)
	u64 : RandomState(state) -> (U64, RandomState(state))
	u64 = |rng| {
		{ value: random_u64, state: next_state } = rng.next()
		(random_u64, next_state)
	}

	## Uniform distribution [0, 1)
	uniform : RandomState(state) -> (F64, RandomState(state))
	uniform = |rng| {
		(random_u64, next_state) = u64(rng)
		random_f64 = u64_to_f64(random_u64)
		(random_f64, next_state)
	}

	## Bounded uniform distribution [a, b)
	bounded_uniform : RandomState(state), (F64, F64) -> Try((F64, RandomState(state)), [InvalidBounds])
	bounded_uniform = |rng, (a, b)| {
		if a > b {
			return Err(InvalidBounds)
		}
		(random_f64, next_state) = uniform(rng)
		(min, max) = (F64.min(a, b), F64.max(a, b))
		rescaled_f64 = min + (max - min) * random_f64
		Ok((rescaled_f64, next_state))
	}

	## Uniform integer in a bounded range [a, b)
	## Uses U128 ranges from a U64 sampling.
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

	## Bernouilli distribution
	## Uses the U64 distribution and separates the range [0, 2^64 - 1] in two portions based on the probability.
	bernouilli : RandomState(state), F64 -> Try((Bool, RandomState(state)), [InvalidProbability])
	bernouilli = |rng, p| {
		if F64.is_nan(p) or p < 0.0 or p > 1.0 {
			return Err(InvalidProbability)
		}
		# U128 threshold to ensure 2^64 can be represented
		threshold = F64.to_u128_wrap(p * F64.pow(2.0, 64.0))
		(value_u64, next_state) = u64(rng)
		acceptance = U64.to_u128(value_u64) < threshold
		Ok((acceptance, next_state))
	}
}

## Use 53 most signifiant bits for F64 precision between [0, 1)
u64_to_f64 = |x| {
	shifted = U64.shr_zf_wrap(x, 11)
	U64.to_f64(shifted) * F64.pow(2.0, -53.0)
}
