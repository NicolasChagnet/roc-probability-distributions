# Test-only dependencies: the package itself stays PRNG-agnostic.
package
	[]
	{
		prng: "https://github.com/niclas-ahden/roc-prng/releases/download/0.4.1/C3JpBYoPwC9SN5aweoh1Dux2K3iy4vfMTdAsWooE1HF5.tar.zst",
		random: "https://github.com/kili-ilo/roc-random/releases/download/0.9.3/HoULZB8QzktiNPYSe9myzy9JQzm1nMbjDPVWoA63QpVf.tar.zst",
		wprng: "../package/main.roc",
	}

import RocPrngTest
import RocRandomTest
import wprng.RandomState

advance : U64 -> { value : U64, state : U64 }
advance = |n| {
	{ value: n, state: n + 1 }
}

# The abstraction must thread any state, not just a PRNG's.
expect {
	rng = RandomState.from(0, advance)
	{ value: first, state: rng1 } = RandomState.next(rng)
	{ value: second, state: rng2 } = RandomState.next(rng1)
	{ value: third, state: _ } = RandomState.next(rng2)
	first == 0 and second == 1 and third == 2
}
