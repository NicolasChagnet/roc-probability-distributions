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
