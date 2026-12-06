## Random state definition
##
## Acts as a wrapper around backend PRNG abstractions for generator, random state, etc.
## Only assumes the existence of a `next` wrapping functional to generate a random U64

## Alias for the output of the `next` function
NextRandomState(state) : { value : U64, state : state }

## Wraps the state and uniform generating function for any PRNG backend.
## Exposes its own next wrapper around the state.
RandomState(state) :: { state : state, next : state -> NextRandomState(state) }.{
	from : state, (state -> NextRandomState(state)) -> RandomState(state)
	from = |initial_state, next_fn| {
		RandomState.({ state: initial_state, next: next_fn })
	}

	next : RandomState(state) -> NextRandomState(RandomState(state))
	next = |RandomState.(rng)| {
		next_fn = rng.next
		result = next_fn(rng.state)

		{ value: result.value, state: RandomState.({ state: result.state, next: next_fn }) }
	}
}
