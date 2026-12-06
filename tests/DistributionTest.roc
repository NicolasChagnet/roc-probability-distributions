DistributionTest := [].{}

import prng.Random as Prng
import wprng.Distribution
import wprng.RandomState

advance : Prng.Seed -> { value : U64, state : Prng.Seed }
advance = |seed| {
	(value, next) = seed.step()
	{ value, state: next }
}

from_seed : U64 -> RandomState(Prng.Seed)
from_seed = |seed| RandomState.from(Prng.seed(seed), advance)

# Deterministic state: each call returns the next scripted U64.
scripted : List(U64) -> RandomState(List(U64))
scripted = |values| RandomState.from(
	values,
	|remaining| {
		match remaining {
			[first, .. as rest] => { value: first, state: rest }
			[] => { value: 0, state: [] }
		}
	},
)

unwrap : Try(a, e) -> a
unwrap = |result| {
	match result {
		Ok(value) => value
		Err(_) => crash "unexpected error"
	}
}

native_values : U64, U64 -> List(U64)
native_values = |seed, count| {
	(result, _) = (0..<count).iter().fold(
		([], Prng.seed(seed)),
		|(acc, seed0), _| {
			(value, seed1) = seed0.step()
			(acc.append(value), seed1)
		},
	)
	result
}

# `u64` passes the backend stream through unchanged.
expect {
	(first, rng1) = Distribution.u64(from_seed(42))
	(second, _) = Distribution.u64(rng1)
	[first, second] == native_values(42, 2)
}

# Bounded uniform rejects inverted bounds.
expect {
	match Distribution.bounded_uniform(from_seed(1), (2.0, 1.0)) {
		Ok(_) => 1 == 0
		Err(InvalidBounds) => 1 == 1
	}
}

# Bounded uniform rejects NaN, infinite, and too-wide bounds.
expect {
	nan = Distribution.bounded_uniform(from_seed(1), (0.0 / 0.0, 1.0))
	infinity = Distribution.bounded_uniform(from_seed(1), (-F64.infinity, 1.0))
	too_wide = Distribution.bounded_uniform(from_seed(1), (-F64.highest, F64.highest))
	match (nan, infinity, too_wide) {
		(Err(InvalidBounds), Err(InvalidBounds), Err(InvalidBounds)) => 1 == 1
		_ => 1 == 0
	}
}

# Equal bounds are allowed and return that bound.
expect {
	(value, _) = unwrap(Distribution.bounded_uniform(from_seed(1), (2.5, 2.5)))
	value == 2.5
}

# The smallest draw maps to the lower bound; the largest stays below the upper bound.
expect {
	(least, _) = unwrap(Distribution.bounded_uniform(scripted([0]), (-2.5, 7.5)))
	(greatest, _) = unwrap(
		Distribution.bounded_uniform(scripted([18446744073709551615]), (-2.5, 7.5)),
	)
	least == -2.5 and greatest >= -2.5 and greatest < 7.5
}

bounded_uniforms : RandomState(state), U64, (F64, F64) -> List(F64)
bounded_uniforms = |rng, count, bounds| {
	(values, _) = (0..<count).iter().fold(
		([], rng),
		|(acc, rng0), _| {
			match Distribution.bounded_uniform(rng0, bounds) {
				Ok((value, rng1)) => (acc.append(value), rng1)
				Err(InvalidBounds) => (acc, rng0)
			}
		},
	)
	values
}

# 10,000 bounded draws must stay in [5, 15), average 10, and fill every unit.
expect {
	values = bounded_uniforms(from_seed(42), 10000, (5.0, 15.0))
	total = values.iter().fold(0.0, |sum, value| sum + value)
	mean = total / 10000.0
	buckets = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9].map(
		|bucket| values.count_if(|value| (value - 5.0).to_u64_wrap() == bucket),
	)
	(values.len() == 10000)
		and values.all(|value| value >= 5.0 and value < 15.0)
		and mean > 9.9
		and mean < 10.1
		and buckets.all(|count| count > 850 and count < 1150)
}

# Bounded integer rejects empty and inverted ranges.
expect {
	inverted = Distribution.bounded_integer(from_seed(1), (10, 0))
	empty = Distribution.bounded_integer(from_seed(1), (5, 5))
	match (inverted, empty) {
		(Err(InvalidBounds), Err(InvalidBounds)) => 1 == 1
		_ => 1 == 0
	}
}

# Draws are reduced into the range: 100 -> 0 and 123456789 -> 9.
expect {
	(low, _) = unwrap(Distribution.bounded_integer(scripted([100]), (0, 10)))
	(high, _) = unwrap(Distribution.bounded_integer(scripted([123456789]), (10, 20)))
	low == 0 and high == 19
}

# A rejected draw advances the state instead of retrying the same value.
expect {
	(value, _) = unwrap(
		Distribution.bounded_integer(scripted([18446744073709551615, 12]), (0, 10)),
	)
	value == 2
}

# The largest bounds still land inside the range.
expect {
	(value, _) = unwrap(
		Distribution.bounded_integer(
			scripted([18446744073709551615]),
			(18446744073709551614, 18446744073709551615),
		),
	)
	value == 18446744073709551614
}

# A state that always rejects hits the recursion limit.
expect {
	always_max = RandomState.from(0, |_| { value: 18446744073709551615, state: 0 })
	match Distribution.bounded_integer(always_max, (0, 3)) {
		Err(MaxRecursion) => 1 == 1
		_ => 1 == 0
	}
}

bounded_integers : RandomState(state), U64, (U64, U64) -> List(U64)
bounded_integers = |rng, count, bounds| {
	(values, _) = (0..<count).iter().fold(
		([], rng),
		|(acc, rng0), _| {
			match Distribution.bounded_integer(rng0, bounds) {
				Ok((value, rng1)) => (acc.append(value), rng1)
				Err(_) => (acc, rng0)
			}
		},
	)
	values
}

# 10,000 integer draws must fill every digit evenly and average 4.5.
expect {
	values = bounded_integers(from_seed(42), 10000, (0, 10))
	total = values.iter().fold(0, |sum, value| sum + value)
	mean = U64.to_f64(total) / 10000.0
	buckets = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9].map(
		|bucket| values.count_if(|value| value == bucket),
	)
	(values.len() == 10000)
		and values.all(|value| value < 10)
		and mean > 4.4
		and mean < 4.6
		and buckets.all(|count| count > 850 and count < 1150)
}

# Probabilities outside [0, 1] and NaN are rejected.
expect {
	negative = Distribution.bernouilli(from_seed(1), -0.5)
	too_large = Distribution.bernouilli(from_seed(1), 1.5)
	nan = Distribution.bernouilli(from_seed(1), 0.0 / 0.0)
	match (negative, too_large, nan) {
		(Err(InvalidProbability), Err(InvalidProbability), Err(InvalidProbability)) => {
			1 == 1
		}
		_ => 1 == 0
	}
}

bernouilli_outcomes : RandomState(state), U64, F64 -> List(Bool)
bernouilli_outcomes = |rng, count, p| {
	(values, _) = (0..<count).iter().fold(
		([], rng),
		|(acc, rng0), _| {
			match Distribution.bernouilli(rng0, p) {
				Ok((value, rng1)) => (acc.append(value), rng1)
				Err(_) => (acc, rng0)
			}
		},
	)
	values
}

# p = 0 never succeeds and p = 1 always succeeds.
expect {
	never = bernouilli_outcomes(from_seed(42), 1000, 0.0)
	always = bernouilli_outcomes(from_seed(42), 1000, 1.0)
	(never.len() == 1000)
		and (always.len() == 1000)
		and never.count_if(|value| value) == 0
		and always.all(|value| value)
}

# The threshold splits at exactly p * 2^64.
expect {
	(low, _) = unwrap(Distribution.bernouilli(scripted([9223372036854775807]), 0.5))
	(high, _) = unwrap(Distribution.bernouilli(scripted([9223372036854775808]), 0.5))
	low and (high == False)
}

# 10,000 draws at p = 0.25 succeed about a quarter of the time.
expect {
	values = bernouilli_outcomes(from_seed(42), 10000, 0.25)
	successes = values.count_if(|value| value)
	(values.len() == 10000) and successes > 2350 and successes < 2650
}

binomial_outcomes : RandomState(state), U64, (F64, U64) -> List(U64)
binomial_outcomes = |rng, count, params| {
	(values, _) = (0..<count).iter().fold(
		([], rng),
		|(acc, rng0), _| {
			match Distribution.binomial(rng0, params) {
				Ok((value, rng1)) => (acc.append(value), rng1)
				Err(_) => (acc, rng0)
			}
		},
	)
	values
}

# Binomial rejects invalid probabilities and zero trials.
expect {
	negative = Distribution.binomial(from_seed(1), (-0.5, 10))
	too_large = Distribution.binomial(from_seed(1), (1.5, 10))
	nan = Distribution.binomial(from_seed(1), (0.0 / 0.0, 10))
	zero_trials = Distribution.binomial(from_seed(1), (0.5, 0))
	match (negative, too_large, nan, zero_trials) {
		(Err(InvalidProbability), Err(InvalidProbability), Err(InvalidProbability), Err(InvalidTrialsNumber)) => {
			1 == 1
		}
		_ => 1 == 0
	}
}

# Binomial performs exactly n trials and advances the state between them.
expect {
	(result, rng1) = unwrap(
		Distribution.binomial(
			scripted([0, 9223372036854775808, 1, 9223372036854775808, 42]),
			(0.5, 4),
		),
	)
	(next, _) = Distribution.u64(rng1)
	result == 2 and next == 42
}

# p = 0 never succeeds and p = 1 always succeeds.
expect {
	(never, _) = unwrap(Distribution.binomial(from_seed(42), (0.0, 100)))
	(always, _) = unwrap(Distribution.binomial(from_seed(42), (1.0, 100)))
	never == 0 and always == 100
}

# 1,000 binomial draws with n = 20 and p = 0.25 average n * p = 5.
expect {
	values = binomial_outcomes(from_seed(42), 1000, (0.25, 20))
	total = values.iter().fold(0, |sum, value| sum + value)
	mean = U64.to_f64(total) / 1000.0
	(values.len() == 1000)
		and values.all(|value| value <= 20)
		and mean > 4.7
		and mean < 5.3
}

geometric_values : RandomState(state), U64, F64 -> List(U64)
geometric_values = |rng, count, p| {
	(values, _) = (0..<count).iter().fold(
		([], rng),
		|(acc, rng0), _| {
			match Distribution.geometric(rng0, p) {
				Ok((value, rng1)) => (acc.append(value), rng1)
				Err(_) => (acc, rng0)
			}
		},
	)
	values
}

geometric_exact_values : RandomState(state), U64, F64 -> List(U64)
geometric_exact_values = |rng, count, p| {
	(values, _) = (0..<count).iter().fold(
		([], rng),
		|(acc, rng0), _| {
			match Distribution.geometric_exact(rng0, p) {
				Ok((value, rng1)) => (acc.append(value), rng1)
				Err(_) => (acc, rng0)
			}
		},
	)
	values
}

# Geometric rejects invalid probabilities, including zero.
expect {
	negative = Distribution.geometric(from_seed(1), -0.5)
	too_large = Distribution.geometric(from_seed(1), 1.5)
	nan = Distribution.geometric(from_seed(1), 0.0 / 0.0)
	zero = Distribution.geometric(from_seed(1), 0.0)
	match (negative, too_large, nan, zero) {
		(Err(InvalidProbability), Err(InvalidProbability), Err(InvalidProbability), Err(InvalidProbability)) => {
			1 == 1
		}
		_ => 1 == 0
	}
}

# Geometric exact rejects invalid probabilities, including zero.
expect {
	negative = Distribution.geometric_exact(from_seed(1), -0.5)
	too_large = Distribution.geometric_exact(from_seed(1), 1.5)
	nan = Distribution.geometric_exact(from_seed(1), 0.0 / 0.0)
	zero = Distribution.geometric_exact(from_seed(1), 0.0)
	match (negative, too_large, nan, zero) {
		(Err(InvalidProbability), Err(InvalidProbability), Err(InvalidProbability), Err(InvalidProbability)) => {
			1 == 1
		}
		_ => 1 == 0
	}
}

# p = 1 succeeds immediately without drawing a uniform value.
expect {
	(first, _) = Distribution.u64(from_seed(42))
	(value, rng1) = unwrap(Distribution.geometric(from_seed(42), 1.0))
	(next, _) = Distribution.u64(rng1)
	value == 1 and next == first
}

# geometric_exact with p = 1 succeeds on the first trial and consumes one draw.
expect {
	(_, rng1) = Distribution.u64(from_seed(42))
	(second, _) = Distribution.u64(rng1)
	(value, rng2) = unwrap(Distribution.geometric_exact(from_seed(42), 1.0))
	(next, _) = Distribution.u64(rng2)
	value == 1 and next == second
}

# The inverse CDF maps U = 0, 0.5, 0.75, 0.875 to 1, 2, 3, 4.
expect {
	rng0 = scripted(
		[0, 9223372036854775808, 13835058055282163712, 16140901064495857664],
	)
	(first, rng1) = unwrap(Distribution.geometric(rng0, 0.5))
	(second, rng2) = unwrap(Distribution.geometric(rng1, 0.5))
	(third, rng3) = unwrap(Distribution.geometric(rng2, 0.5))
	(fourth, _) = unwrap(Distribution.geometric(rng3, 0.5))
	[first, second, third, fourth] == [1, 2, 3, 4]
}

# Two failures then a success return 3 and consume exactly three draws.
expect {
	(result, rng1) = unwrap(
		Distribution.geometric_exact(
			scripted([9223372036854775808, 9223372036854775808, 0, 42]),
			0.5,
		),
	)
	(next, _) = Distribution.u64(rng1)
	result == 3 and next == 42
}

# A tiny p and a large U exceed the U64 range.
expect {
	match Distribution.geometric(scripted([18446744073709551615]), 1e-20) {
		Err(ComputationError) => 1 == 1
		_ => 1 == 0
	}
}

# 10,000 geometric draws with p = 0.25 average 1 / p = 4 and start at 1.
expect {
	values = geometric_values(from_seed(42), 10000, 0.25)
	total = values.iter().fold(0, |sum, value| sum + value)
	mean = U64.to_f64(total) / 10000.0
	ones = values.count_if(|value| value == 1)
	(values.len() == 10000)
		and values.all(|value| value >= 1)
		and mean > 3.85
		and mean < 4.15
		and ones > 2350
		and ones < 2650
}

# 10,000 exact geometric draws with p = 0.5 average 1 / p = 2.
expect {
	values = geometric_exact_values(from_seed(42), 10000, 0.5)
	total = values.iter().fold(0, |sum, value| sum + value)
	mean = U64.to_f64(total) / 10000.0
	ones = values.count_if(|value| value == 1)
	(values.len() == 10000)
		and values.all(|value| value >= 1)
		and mean > 1.93
		and mean < 2.07
		and ones > 4850
		and ones < 5150
}
