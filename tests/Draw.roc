import wprng.RandomState

Draw := [].{

	## Draw `count` U64 values, returning them with the advanced state.
	draw : RandomState(state), U64 -> (List(U64), RandomState(state))
	draw = |rng, count| {
		(0..<count).iter().fold(
			([], rng),
			|(values, rng0), _| {
				{ value, state: rng1 } = RandomState.next(rng0)
				(values.append(value), rng1)
			},
		)
	}

	## Map a U64 to a uniform F64 in [0, 1) using its top 53 bits.
	##
	## The package derives F64 values from U64 draws; tests use this to check the
	## resulting distribution without relying on any PRNG backend's float conversion.
	to_unit_f64 : U64 -> F64
	to_unit_f64 = |value| value.shr_wrap(11).to_f64() / 9007199254740992.0
}
