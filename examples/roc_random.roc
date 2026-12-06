# Wrap roc-random (PCG) as a RandomState once. Every distribution takes the
# returned state and gives back the next one, so the backend stays abstract.
#
# Run with: roc run examples/roc_random.roc

app [main!] {
	pf: platform "https://github.com/roc-lang/basic-cli/releases/download/0.28.1/7brgwR8YUqfeGrkdfF1V4GPPN7DnP7ftqub9KcrTEZtr.tar.zst",
	random: "https://github.com/kili-ilo/roc-random/releases/download/0.9.3/HoULZB8QzktiNPYSe9myzy9JQzm1nMbjDPVWoA63QpVf.tar.zst",
	wprng: "../package/main.roc",
}

import pf.Stdout
import random.Random as Pcg
import wprng.Distribution
import wprng.RandomState

generator : Pcg.Generator(U64)
generator = Pcg.u64

advance : Pcg.State -> { value : U64, state : Pcg.State }
advance = |state| {
	generation = Pcg.step(state, generator)
	{ value: generation.value, state: generation.state }
}

unwrap = |result| {
	match result {
		Ok(value) => value
		Err(_) => crash "unexpected distribution error"
	}
}

main! = |_args| {
	state0 = RandomState.from(Pcg.seed(1234), advance)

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

	_ = Stdout.line!("roc-random (PCG), seed 1234")?
	_ = Stdout.line!("u64: ${U64.to_str(u64_value)}")?
	_ = Stdout.line!("uniform [0, 1): ${F64.to_str(uniform_value)}")?
	_ = Stdout.line!("bounded_uniform [-2, 2): ${F64.to_str(bounded_value)}")?
	_ = Stdout.line!("bounded_integer [0, 10): ${U64.to_str(bounded_int_value)}")?
	_ = Stdout.line!("bernouilli p=0.5: ${bernouilli_text}")?
	_ = Stdout.line!("binomial p=0.5 n=10: ${U64.to_str(binomial_value)}")?
	_ = Stdout.line!("geometric p=0.5: ${U64.to_str(geometric_value)}")?
	Stdout.line!("geometric_exact p=0.5: ${U64.to_str(geometric_exact_value)}")
}
