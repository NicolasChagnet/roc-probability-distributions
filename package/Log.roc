## Natural logarithm for F64.
##
## Roc 0.1.0 has no logarithm builtin. This splits x into m * 2^e, keeps m in
## [sqrt(2)/2, sqrt(2)], and evaluates ln(m) = 2 * atanh((m - 1) / (m + 1)) with
## a series. The result is within one ulp of the correctly rounded value.

## Namespace for logarithm functions.
Log := [].{

	## Natural logarithm of a float.
	## Returns NaN for negative inputs and -Infinity for 0.
	ln : F64 -> F64
	ln = |x| {
		if F64.is_nan(x) or x < 0.0 {
			return F64.nan
		}
		if x == 0.0 {
			return -F64.infinity
		}
		if F64.is_infinite(x) {
			return F64.infinity
		}

		# Subnormals are scaled into the normal range; the exponent is corrected.
		(base, offset) = if x < smallest_normal {
			(x * F64.pow(2.0, 1022.0), -1022.0)
		} else {
			(x, 0.0)
		}

		bits = F64.to_bits(base)
		exponent_bits = U64.bitwise_and(U64.shr_zf_wrap(bits, 52), 0x7FF)
		fraction_bits = U64.bitwise_and(bits, 0xFFFFFFFFFFFFF)
		mantissa = F64.from_bits(U64.bitwise_or(fraction_bits, 0x3FF0000000000000))
		exponent = U64.to_f64(exponent_bits) - 1023.0 + offset

		# Halve mantissas above sqrt(2) so the series argument stays small.
		(m, e) = if mantissa > sqrt_2 {
			(mantissa / 2.0, exponent + 1.0)
		} else {
			(mantissa, exponent)
		}

		# |z| <= (sqrt(2) - 1) / (sqrt(2) + 1) ~= 0.172, so ten terms suffice.
		z = (m - 1.0) / (m + 1.0)
		e * ln_2 + 2.0 * z * atanh_factor(z)
	}

	## Logarithm of `x` in an arbitrary `base`, i.e. log_base(x).
	## Returns NaN when `base <= 0`, `base == 1`, or `x < 0`.
	## The result can be a few ulp off because it divides two logarithms.
	log : F64, F64 -> F64
	log = |base, x| {
		if base <= 0.0 or base == 1.0 {
			return F64.nan
		}
		ln(x) / ln(base)
	}
}

## Factor such that atanh(z) = z * atanh_factor(z).
atanh_factor = |z| {
	z2 = z * z
	1.0
		+ z2 * (0.3333333333333333 + z2 * (0.2 + z2 * (0.14285714285714285 + z2 * (0.1111111111111111 + z2 * (0.09090909090909091 + z2 * (0.07692307692307693 + z2 * (0.06666666666666667 + z2 * (0.058823529411764705 + z2 * 0.05263157894736842))))))))
}

ln_2 : F64
ln_2 = 0.6931471805599453

sqrt_2 : F64
sqrt_2 = 1.4142135623730951

smallest_normal : F64
smallest_normal = 2.2250738585072014e-308
