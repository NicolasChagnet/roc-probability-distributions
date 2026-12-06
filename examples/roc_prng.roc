# Wrap roc-prng (SplitMix64) as a RandomState once. Every distribution takes
# the returned state and gives back the next one, so the backend stays abstract.
#
# Run with: roc run examples/roc_prng.roc

app [main!] {
	pf: platform "https://github.com/roc-lang/basic-cli/releases/download/0.28.1/7brgwR8YUqfeGrkdfF1V4GPPN7DnP7ftqub9KcrTEZtr.tar.zst",
	prng: "https://github.com/niclas-ahden/roc-prng/releases/download/0.4.1/C3JpBYoPwC9SN5aweoh1Dux2K3iy4vfMTdAsWooE1HF5.tar.zst",
	wprng: "../package/main.roc",
}

import pf.Stdout
import prng.Random as Prng
import wprng.Distribution
import wprng.RandomState

advance : Prng.Seed -> { value : U64, state : Prng.Seed }
advance = |seed| {
	(value, next) = seed.step()
	{ value, state: next }
}

unwrap = |result| {
	match result {
		Ok(value) => value
		Err(_) => crash "unexpected distribution error"
	}
}

main! = |_args| {
	state0 = RandomState.from(Prng.seed(42), advance)

	(u64_value, state1) = Distribution.u64(state0)
	(uniform_value, state2) = Distribution.uniform(state1)
	(bounded_value, state3) = unwrap(Distribution.bounded_uniform(state2, (-2.0, 2.0)))
	(bounded_int_value, state4) = unwrap(Distribution.bounded_integer(state3, (0, 10)))
	(bernouilli_value, state5) = unwrap(Distribution.bernouilli(state4, 0.5))
	(binomial_value, state6) = unwrap(Distribution.binomial(state5, (0.5, 10)))
	(geometric_value, state7) = unwrap(Distribution.geometric(state6, 0.5))
	(geometric_exact_value, _) = unwrap(Distribution.geometric_exact(state7, 0.5))

	bernouilli_text = if bernouilli_value {
		"true"
	} else {
		"false"
	}

	_ = Stdout.line!("roc-prng (SplitMix64), seed 42")?
	_ = Stdout.line!("u64: ${U64.to_str(u64_value)}")?
	_ = Stdout.line!("uniform [0, 1): ${F64.to_str(uniform_value)}")?
	_ = Stdout.line!("bounded_uniform [-2, 2): ${F64.to_str(bounded_value)}")?
	_ = Stdout.line!("bounded_integer [0, 10): ${U64.to_str(bounded_int_value)}")?
	_ = Stdout.line!("bernouilli p=0.5: ${bernouilli_text}")?
	_ = Stdout.line!("binomial p=0.5 n=10: ${U64.to_str(binomial_value)}")?
	_ = Stdout.line!("geometric p=0.5: ${U64.to_str(geometric_value)}")?
	Stdout.line!("geometric_exact p=0.5: ${U64.to_str(geometric_exact_value)}")
}
