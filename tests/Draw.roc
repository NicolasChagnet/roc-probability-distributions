import wprng.Distribution
import wprng.RandomState

Draw := [].{

	## Draw `count` U64 values, returning them with the advanced state.
	draw : RandomState(state), U64 -> (List(U64), RandomState(state))
	draw = |rng, count| {
		(0..<count).iter().fold(
			([], rng),
			|(values, rng0), _| {
				(value, rng1) = Distribution.u64(rng0)
				(values.append(value), rng1)
			},
		)
	}

	## Draw `count` uniform F64 values in [0, 1), returning them with the advanced state.
	draw_uniforms : RandomState(state), U64 -> (List(F64), RandomState(state))
	draw_uniforms = |rng, count| {
		(0..<count).iter().fold(
			([], rng),
			|(values, rng0), _| {
				(value, rng1) = Distribution.uniform(rng0)
				(values.append(value), rng1)
			},
		)
	}
}
