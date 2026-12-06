# Speed benchmarks for the distribution implementations.
#
# Run with `just bench` (which uses `--opt=speed`). Each benchmark draws
# `draws` values, three times, and keeps the fastest round. A checksum of every
# drawn value is printed so the optimizer cannot discard the loops.
#
# Distribution parameters (bounds, probability) are constants, so the compiler
# hoists their setup out of the hot loop. These numbers measure the steady-state
# per-draw cost, not one-off argument validation.

app [main!] {
	pf: platform "https://github.com/roc-lang/basic-cli/releases/download/0.28.1/7brgwR8YUqfeGrkdfF1V4GPPN7DnP7ftqub9KcrTEZtr.tar.zst",
	prng: "https://github.com/niclas-ahden/roc-prng/releases/download/0.4.1/C3JpBYoPwC9SN5aweoh1Dux2K3iy4vfMTdAsWooE1HF5.tar.zst",
	wprng: "../package/main.roc",
}

import pf.Duration
import pf.Monotonic
import pf.Stdout
import prng.Random as Prng
import wprng.Distribution
import wprng.RandomState

seed : U64
seed = 42

# Draws per timed round. `bench!` runs three rounds and reports the fastest.
draws : U64
draws = 10_000_000

warmup_draws : U64
warmup_draws = 1_000_000

Row : { name : Str, nanos : U64, sink : U64 }

advance = |seed0| {
	(value, next) = seed0.step()
	{ value, state: next }
}

from_seed = |seed0| RandomState.from(Prng.seed(seed0), advance)

# --- Benchmark loops ---------------------------------------------------------
# Each loop consumes `count` draws from a state and folds every result into a
# U64 sink. The sink keeps the work observable.

loop_floor = |state, count| {
	sink = (0..<count).iter().fold(
		0,
		|acc, index| U64.bitwise_xor(acc, index),
	)
	(sink, state)
}

loop_native = |seed0, count| {
	(0..<count).iter().fold(
		(0, seed0),
		|(sink, state), _| {
			(value, next) = state.step()
			(U64.bitwise_xor(sink, value), next)
		},
	)
}

# The same distributions from the backend, for comparison with the package.
loop_native_bool = |seed0, count| {
	(0..<count).iter().fold(
		(0, seed0),
		|(sink, state), _| {
			(value, next) = state.bool()
			outcome = if value {
				1
			} else {
				0
			}
			(U64.bitwise_xor(sink, outcome), next)
		},
	)
}

loop_native_below = |seed0, count| {
	(0..<count).iter().fold(
		(0, seed0),
		|(sink, state), _| {
			(value, next) = state.u64_below(10)
			(U64.bitwise_xor(sink, value), next)
		},
	)
}

# The same rejection-heavy range through the backend's own bounded draw.
loop_native_below_worst = |seed0, count| {
	(0..<count).iter().fold(
		(0, seed0),
		|(sink, state), _| {
			(value, next) = state.u64_below(9223372036854775809)
			(U64.bitwise_xor(sink, value), next)
		},
	)
}

loop_u64 = |rng0, count| {
	(0..<count).iter().fold(
		(0, rng0),
		|(sink, rng), _| {
			(value, next) = Distribution.u64(rng)
			(U64.bitwise_xor(sink, value), next)
		},
	)
}

loop_uniform = |rng0, count| {
	(0..<count).iter().fold(
		(0, rng0),
		|(sink, rng), _| {
			(value, next) = Distribution.uniform(rng)
			(U64.bitwise_xor(sink, F64.to_bits(value)), next)
		},
	)
}

loop_bounded_uniform = |rng0, count| {
	(0..<count).iter().fold(
		(0, rng0),
		|(sink, rng), _| {
			match Distribution.bounded_uniform(rng, (5.0, 15.0)) {
				Ok((value, next)) => (U64.bitwise_xor(sink, F64.to_bits(value)), next)
				Err(_) => (sink, rng)
			}
		},
	)
}

loop_bounded_integer_small = |rng0, count| {
	(0..<count).iter().fold(
		(0, rng0),
		|(sink, rng), _| {
			match Distribution.bounded_integer(rng, (0, 10)) {
				Ok((value, next)) => (U64.bitwise_xor(sink, value), next)
				Err(_) => (sink, rng)
			}
		},
	)
}

# A range just above 2^63 rejects about half of all draws, so this exercises
# the rejection-sampling path.
loop_bounded_integer_worst = |rng0, count| {
	(0..<count).iter().fold(
		(0, rng0),
		|(sink, rng), _| {
			match Distribution.bounded_integer(rng, (0, 9223372036854775809)) {
				Ok((value, next)) => (U64.bitwise_xor(sink, value), next)
				Err(_) => (sink, rng)
			}
		},
	)
}

loop_bernouilli = |rng0, count| {
	(0..<count).iter().fold(
		(0, rng0),
		|(sink, rng), _| {
			match Distribution.bernouilli(rng, 0.5) {
				Ok((value, next)) => {
					outcome = if value {
						1
					} else {
						0
					}
					(U64.bitwise_xor(sink, outcome), next)
				}
				Err(_) => (sink, rng)
			}
		},
	)
}

loop_binomial = |rng0, count| {
	(0..<count).iter().fold(
		(0, rng0),
		|(sink, rng), _| {
			match Distribution.binomial(rng, (0.5, 10)) {
				Ok((value, next)) => (U64.bitwise_xor(sink, value), next)
				Err(_) => (sink, rng)
			}
		},
	)
}

loop_geometric = |rng0, count| {
	(0..<count).iter().fold(
		(0, rng0),
		|(sink, rng), _| {
			match Distribution.geometric(rng, 0.5) {
				Ok((value, next)) => (U64.bitwise_xor(sink, value), next)
				Err(_) => (sink, rng)
			}
		},
	)
}

loop_geometric_exact = |rng0, count| {
	(0..<count).iter().fold(
		(0, rng0),
		|(sink, rng), _| {
			match Distribution.geometric_exact(rng, 0.5) {
				Ok((value, next)) => (U64.bitwise_xor(sink, value), next)
				Err(_) => (sink, rng)
			}
		},
	)
}

# --- Timing ------------------------------------------------------------------

# One timed run: returns the elapsed nanoseconds, the sink, and the advanced
# state. The state is chained between rounds so repeated rounds are not
# identical and cannot be merged by the optimizer.
time_draws! = |initial, count, loop| {
	start = Monotonic.now!()
	(sink, state) = loop(initial, count)
	(Duration.to_nanos(start.elapsed!()), sink, state)
}

# Warm up once, then time three rounds and keep the fastest.
bench! = |name, initial, loop| {
	(_warm_nanos, _warm_sink, warm_state) = time_draws!(initial, warmup_draws, loop)
	(first_nanos, first_sink, first_state) = time_draws!(warm_state, draws, loop)
	(second_nanos, second_sink, second_state) = time_draws!(first_state, draws, loop)
	(third_nanos, third_sink, _final_state) = time_draws!(
		second_state,
		draws,
		loop,
	)

	best_nanos = U64.min(U64.min(first_nanos, second_nanos), third_nanos)
	sink = U64.bitwise_xor(U64.bitwise_xor(first_sink, second_sink), third_sink)
	{ name, nanos: best_nanos, sink }
}

# --- Output ------------------------------------------------------------------

pad_end : Str, U64 -> Str
pad_end = |text, width| {
	padding = width - Str.count_utf8_bytes(text)
	text.concat(Str.repeat(" ", padding))
}

formatted_rate : U64 -> Str
formatted_rate = |nanos| {
	rate = draws * 1000 // nanos
	U64.to_str(rate)
}

formatted_ns : U64 -> Str
formatted_ns = |nanos| {
	tenths = nanos * 10 // draws
	whole = tenths // 10
	fraction = tenths % 10
	"${U64.to_str(whole)}.${U64.to_str(fraction)}"
}

formatted_ratio : U64, U64 -> Str
formatted_ratio = |nanos, baseline| {
	tenths = if baseline == 0 {
		10
	} else {
		nanos * 10 // baseline
	}
	whole = tenths // 10
	fraction = tenths % 10
	"${U64.to_str(whole)}.${U64.to_str(fraction)}x"
}

print_row! = |row, baseline| {
	Stdout.line!(
		"${pad_end(row.name, 30)} ${pad_end(formatted_ns(row.nanos), 8)} ${pad_end(formatted_rate(row.nanos), 10)} ${formatted_ratio(row.nanos, baseline)}",
	)
}

main! = |_args| {
	floor = bench!("iteration floor", Prng.seed(seed), loop_floor)
	raw = bench!("raw prng step", Prng.seed(seed), loop_native)
	native_bool = bench!("prng bool (roc-prng)", Prng.seed(seed), loop_native_bool)
	native_below = bench!(
		"prng u64_below(10)",
		Prng.seed(seed),
		loop_native_below,
	)
	native_below_worst = bench!(
		"prng u64_below worst-case",
		Prng.seed(seed),
		loop_native_below_worst,
	)
	u64 = bench!("u64 (wrapper)", from_seed(seed), loop_u64)
	uniform = bench!("uniform [0, 1)", from_seed(seed), loop_uniform)
	bounded_uniform = bench!(
		"bounded_uniform [5, 15)",
		from_seed(seed),
		loop_bounded_uniform,
	)
	bounded_integer = bench!(
		"bounded_integer [0, 10)",
		from_seed(seed),
		loop_bounded_integer_small,
	)
	bounded_integer_worst = bench!(
		"bounded_integer worst-case",
		from_seed(seed),
		loop_bounded_integer_worst,
	)
	bernouilli = bench!("bernouilli p=0.5", from_seed(seed), loop_bernouilli)
	binomial = bench!("binomial p=0.5 n=10", from_seed(seed), loop_binomial)
	geometric = bench!("geometric p=0.5", from_seed(seed), loop_geometric)
	geometric_exact = bench!(
		"geometric_exact p=0.5",
		from_seed(seed),
		loop_geometric_exact,
	)

	rows = [
		floor,
		raw,
		native_bool,
		native_below,
		native_below_worst,
		u64,
		uniform,
		bounded_uniform,
		bounded_integer,
		bounded_integer_worst,
		bernouilli,
		binomial,
		geometric,
		geometric_exact,
	]
	checksum = rows.iter().fold(0, |acc, row| U64.bitwise_xor(acc, row.sink))

	_ = Stdout.line!("")?
	_ = Stdout.line!("Roc probability distributions benchmark")?
	_ = Stdout.line!(
		"best of 3 rounds, ${U64.to_str(draws)} draws per round, seed ${U64.to_str(seed)}",
	)?
	_ = Stdout.line!("")?
	_ = Stdout.line!(
		"${pad_end("name", 30)} ${pad_end("ns/draw", 8)} ${pad_end("Mdraws/s", 10)} vs raw",
	)?
	_ = print_row!(floor, raw.nanos)?
	_ = print_row!(raw, raw.nanos)?
	_ = print_row!(native_bool, raw.nanos)?
	_ = print_row!(native_below, raw.nanos)?
	_ = print_row!(native_below_worst, raw.nanos)?
	_ = print_row!(u64, raw.nanos)?
	_ = print_row!(uniform, raw.nanos)?
	_ = print_row!(bounded_uniform, raw.nanos)?
	_ = print_row!(bounded_integer, raw.nanos)?
	_ = print_row!(bounded_integer_worst, raw.nanos)?
	_ = print_row!(bernouilli, raw.nanos)?
	_ = print_row!(binomial, raw.nanos)?
	_ = print_row!(geometric, raw.nanos)?
	_ = print_row!(geometric_exact, raw.nanos)?
	_ = Stdout.line!("")?
	Stdout.line!("checksum ${U64.to_str(checksum)}")
}
