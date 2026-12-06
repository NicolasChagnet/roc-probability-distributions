RocPrngTest := [].{}

import prng.Random as Prng
import wprng.RandomState
import Draw exposing [draw, to_unit_f64]

advance : Prng.Seed -> { value : U64, state : Prng.Seed }
advance = |seed| {
	(value, next) = seed.step()
	{ value, state: next }
}

from_seed : U64 -> RandomState(Prng.Seed)
from_seed = |seed| RandomState.from(Prng.seed(seed), advance)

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

# The wrapped stream must be exactly SplitMix64's stream for the same seed.
expect {
	(values, _) = draw(from_seed(42), 20)
	native = native_values(42, 20)
	values == native
}

# The state must move: two draws from one seed must differ.
expect {
	{ value: first, state: rng } = RandomState.next(from_seed(42))
	{ value: second, state: _ } = RandomState.next(rng)
	first != second
}

# The same seed must replay the stream; a different seed must diverge.
expect {
	(a, _) = draw(from_seed(42), 20)
	(b, _) = draw(from_seed(42), 20)
	(c, _) = draw(from_seed(43), 20)
	a == b and a != c
}

# 1000 U64 draws, mapped to [0, 1), must average near 0.5 and cover every tenth.
expect {
	(values, _) = draw(from_seed(7), 1000)
	uniforms = values.map(to_unit_f64)
	total = uniforms.iter().fold(0.0, |sum, value| sum + value)
	mean = total / 1000.0
	bucket_counts = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9].map(
		|bucket| {
			uniforms.count_if(|value| (value * 10.0).to_u64_wrap() == bucket)
		},
	)
	uniforms.all(|value| value >= 0.0 and value < 1.0)
		and mean > 0.45
		and mean < 0.55
		and bucket_counts.all(|count| count > 50)
}

# Reading the same state twice must not consume it.
expect {
	rng = from_seed(42)
	a = RandomState.next(rng)
	b = RandomState.next(rng)
	a.value == b.value
}
