UniformTest := [].{}

import prng.Random as Prng
import wprng.Distribution
import wprng.RandomState
import Draw exposing [draw_uniforms]

advance : Prng.Seed -> { value : U64, state : Prng.Seed }
advance = |seed| {
	(value, next) = seed.step()
	{ value, state: next }
}

from_seed : U64 -> RandomState(Prng.Seed)
from_seed = |seed| RandomState.from(Prng.seed(seed), advance)

# State whose U64 draws are multiples of 2^11: the top 53 bits equal the state.
scaled : U64 -> RandomState(U64)
scaled = |start| RandomState.from(start, |n| { value: n * 2048, state: n + 1 })

# Each value is the top 53 bits of one draw, divided by 2^53, and the state advances by one draw.
expect {
	step = F64.pow(2.0, -53.0)
	(first, rng1) = Distribution.uniform(scaled(0))
	(second, rng2) = Distribution.uniform(rng1)
	(third, _) = Distribution.uniform(rng2)
	first == 0.0 and second == step and third == 2.0 * step
}

# The largest U64 maps to the largest F64 below 1.0, never to 1.0.
expect {
	maxed : RandomState(U64)
	maxed = RandomState.from(0, |_| { value: 18446744073709551615, state: 0 })
	(value, _) = Distribution.uniform(maxed)
	(value < 1.0) and (1.0 - value == F64.pow(2.0, -53.0))
}

# 10,000 draws must all land in [0, 1).
expect {
	(values, _) = draw_uniforms(from_seed(42), 10000)
	values.all(|value| value >= 0.0 and value < 1.0)
}

# 10,000 draws must average near 0.5 and fill every decile.
expect {
	(values, _) = draw_uniforms(from_seed(42), 10000)
	total = values.iter().fold(0.0, |sum, value| sum + value)
	mean = total / 10000.0
	buckets = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9].map(
		|bucket| values.count_if(|value| (value * 10.0).to_u64_wrap() == bucket),
	)
	mean > 0.49 and mean < 0.51 and buckets.all(|count| count > 850 and count < 1150)
}
