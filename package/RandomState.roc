## Random state wrapper for PRNG backends.
##
## Wraps a backend state and a function that produces the next U64. This is the
## only capability the distributions require from a backend.

## Output of one backend step.
NextRandomState(state) : { value : U64, state : state }

## Wraps a backend state and step function.
RandomState(state) :: { state : state, next : state -> NextRandomState(state) }.{

	## Build a RandomState from an initial state and step function.
	from : state, (state -> NextRandomState(state)) -> RandomState(state)
	from = |initial_state, next_fn| {
		RandomState.({ state: initial_state, next: next_fn })
	}

	## Draw one U64 and return it with the advanced state.
	next : RandomState(state) -> NextRandomState(RandomState(state))
	next = |RandomState.(rng)| {
		next_fn = rng.next
		result = next_fn(rng.state)

		{ value: result.value, state: RandomState.({ state: result.state, next: next_fn }) }
	}
}
