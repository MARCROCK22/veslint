module rules

import math.big
import math.bits

// JavaScript's BigInts on math.big, up to V8's 2^30 bits: the operators, with the RangeErrors V8
// gives by the 64-bit digits a result may need, and what math.big does in a time that grows with the
// square of the length, for the long ones: products by a number-theoretic transform, quotients by
// Newton's reciprocal, and the decimal digits by halves.

// js_max_bigint_digits is V8's BigInt::kMaxLength.
const js_max_bigint_digits = i64(1) << 24

// js_long_bigint is the number of digits of math.big from which a product is a transform.
const js_long_bigint = 3000

// js_bigint_length is how many 64-bit digits V8 keeps of a BigInt.
fn js_bigint_length(x big.Integer) i64 {
	return (i64(x.bit_len()) + 63) / 64
}

// js_bigint_limbs are the digits of math.big's representation (of big.digit_bits bits, the lowest
// first), read without copying them.
fn js_bigint_limbs(x &big.Integer) []u64 {
	return unsafe { *(&[]u64(voidptr(x))) }
}

// js_bigint_operation applies an operator to two BigInts; none for a RangeError and for `>>>`.
fn js_bigint_operation(operator string, x big.Integer, y big.Integer) ?big.Integer {
	match operator {
		'+', '-' {
			same := (x.signum < 0) == (y.signum < 0)
			longest := if js_bigint_length(x) > js_bigint_length(y) {
				js_bigint_length(x)
			} else {
				js_bigint_length(y)
			}
			if longest >= js_max_bigint_digits && same == (operator == '+') {
				return none
			}
			return if operator == '+' { x + y } else { x - y }
		}
		'*' {
			return js_bigint_multiply(x, y)
		}
		'/', '%' {
			if y.signum == 0 {
				return none
			}
			quotient, remainder := js_bigint_divide(x, y)
			return if operator == '/' { quotient } else { remainder }
		}
		'**' {
			return js_bigint_power(x, y)
		}
		'<<', '>>' {
			// A negative amount shifts the other way. Left: a RangeError beyond 2^30 bits; right:
			// rounded toward minus infinity, 0n or -1n for any amount past the bits of x.
			left := (operator == '<<') == (y.signum >= 0)
			amount := y.abs()
			if x.signum == 0 || amount.signum == 0 {
				return x
			}
			if left {
				if amount.bit_len() > 31
					|| (i64(x.bit_len()) + amount.int() + 63) / 64 > js_max_bigint_digits {
					return none
				}
				return x.left_shift(u32(amount.int()))
			}
			if amount.bit_len() > 31 || amount.int() >= x.bit_len() {
				return if x.signum < 0 { big.one_int.neg() } else { big.zero_int }
			}
			n := u32(amount.int())
			if x.signum < 0 {
				return x.bitwise_com().right_shift(n).bitwise_com()
			}
			return x.right_shift(n)
		}
		'&', '|', '^' {
			return stv_bigint_bitwise(operator, x, y)
		}
		else {
			return none
		}
	}
}

// js_bigint_multiply is V8's product: a RangeError when the digits of both are more than its limit.
fn js_bigint_multiply(x big.Integer, y big.Integer) ?big.Integer {
	if x.signum == 0 || y.signum == 0 {
		return big.zero_int
	}
	if js_bigint_length(x) + js_bigint_length(y) > js_max_bigint_digits {
		return none
	}
	return js_bigint_product(x, y)
}

fn js_bigint_product(x big.Integer, y big.Integer) big.Integer {
	a := js_bigint_limbs(&x)
	b := js_bigint_limbs(&y)
	if a.len < js_long_bigint || b.len < js_long_bigint {
		return x * y
	}
	product := js_bigint_from_words(js_multiply_words(js_bigint_words(x), js_bigint_words(y),
		u64(1) << 16), 1)
	return if x.signum != y.signum { product.neg() } else { product }
}

// js_bigint_power ports BigInt::Exponentiate.
fn js_bigint_power(x big.Integer, y big.Integer) ?big.Integer {
	if y.signum < 0 {
		return none
	}
	if y.signum == 0 {
		return big.one_int
	}
	if x.signum == 0 {
		return x
	}
	if x.abs_cmp(big.one_int) == 0 {
		return if x.signum < 0 && !y.is_odd() { big.one_int } else { x }
	}
	if y.bit_len() > 31 || u64(y.int()) >= js_max_bigint_bits {
		return none
	}
	mut n := y.int()
	mut result := big.one_int
	if x.abs().is_power_of_2() {
		size := u64(x.bit_len() - 1) * u64(n)
		// What the last product of the general case needs.
		if (size + 64) / 64 > u64(js_max_bigint_digits) {
			return none
		}
		result = big.one_int.left_shift(u32(size))
		return if x.signum < 0 && n & 1 == 1 { result.neg() } else { result }
	}
	mut square := x
	mut started := false
	for {
		if n & 1 == 1 {
			result = if started { js_bigint_multiply(result, square)? } else { square }
			started = true
		}
		n >>= 1
		if n == 0 {
			break
		}
		square = js_bigint_multiply(square, square)?
	}
	return result
}

// js_bigint_divide truncates toward zero, and the remainder has the sign of the dividend.
fn js_bigint_divide(x big.Integer, y big.Integer) (big.Integer, big.Integer) {
	a := js_bigint_limbs(&x)
	b := js_bigint_limbs(&y)
	if b.len < js_long_bigint || a.len - b.len < js_long_bigint {
		return x.div_mod(y)
	}
	mut quotient, remainder := js_divide_long(x.abs(), y.abs())
	if x.signum != y.signum {
		quotient = quotient.neg()
	}
	return quotient, if x.signum < 0 { remainder.neg() } else { remainder }
}

// js_divide_long divides two positive BigInts by the reciprocal of the divisor: floor(2^n / y),
// from one of half the precision by Newton's step.
fn js_divide_long(x big.Integer, y big.Integer) (big.Integer, big.Integer) {
	size := y.bit_len()
	// The quotient by blocks as long as the divisor: x is read from its highest one.
	reciprocal := js_reciprocal(y, size)
	mut quotient := big.zero_int
	mut rest := big.zero_int
	blocks := (x.bit_len() + size - 1) / size
	for i := blocks - 1; i >= 0; i-- {
		high := x.right_shift(u32(i * size))
		block := high - high.right_shift(u32(size)).left_shift(u32(size))
		rest = rest.left_shift(u32(size)) + block
		mut q := js_bigint_product(rest, reciprocal).right_shift(u32(2 * size))
		mut r := rest - js_bigint_product(q, y)
		for !(r < y) {
			q = q + big.one_int
			r = r - y
		}
		quotient = quotient.left_shift(u32(size)) + q
		rest = r
	}
	return quotient, rest
}

// js_reciprocal is floor(2^(2n) / y), or up to two less, for a `y` of n bits.
fn js_reciprocal(y big.Integer, n int) big.Integer {
	one := big.one_int.left_shift(u32(2 * n))
	if n <= js_long_bigint * big.digit_bits {
		return one / y
	}
	half := n / 2 + 2
	high := y.right_shift(u32(n - half))
	near := js_reciprocal(high, half).left_shift(u32(n - half))
	// near * (2^(2n + 1) - y * near) / 2^(2n)
	mut r := js_bigint_product(near, one.left_shift(1) - js_bigint_product(y, near)).right_shift(u32(2 * n))
	for {
		left := one - js_bigint_product(r, y)
		if left.signum < 0 {
			r = r - big.one_int
			continue
		}
		if !(left < y) {
			r = r + left / y
		}
		return r
	}
	return r
}

// js_bigint_words are the 16-bit parts of a magnitude, the lowest first.
@[direct_array_access]
fn js_bigint_words(x big.Integer) []u64 {
	limbs := js_bigint_limbs(&x)
	mut out := []u64{cap: limbs.len * 4}
	mut held := u64(0)
	mut size := 0
	for limb in limbs {
		// 60 bits after at most 12 held ones.
		mut value := held | (limb << u32(size))
		mut bits_left := size + big.digit_bits
		mut rest := if size > 4 { limb >> u32(64 - size) } else { u64(0) }
		for bits_left >= 16 {
			out << value & 0xffff
			value = (value >> 16) | (rest << 48)
			rest >>= 16
			bits_left -= 16
		}
		held = value
		size = bits_left
	}
	if held != 0 {
		out << held
	}
	return out
}

// js_bigint_from_words is the BigInt of 16-bit parts, the lowest first.
fn js_bigint_from_words(words []u64, signum int) big.Integer {
	mut end := words.len
	for end > 0 && words[end - 1] == 0 {
		end--
	}
	mut bytes := []u8{cap: end * 2}
	for i := end - 1; i >= 0; i-- {
		bytes << u8(words[i] >> 8)
		bytes << u8(words[i])
	}
	return big.integer_from_bytes(bytes, signum: signum)
}

// The transform: modulo 2^64 - 2^32 + 1, where 7 generates the units and 2^32 divides their number.
// The parts of the product of two of 16 bits (or of four decimal digits) stay below it for any
// length a BigInt may have.
const js_ntt_prime = u64(0xffffffff00000001)
const js_ntt_epsilon = u64(0xffffffff)
const js_ntt_root = u64(1753635133440165772) // of order 2^32

@[inline]
fn js_ntt_add(a u64, b u64) u64 {
	s := a + b
	return if s < a || s >= js_ntt_prime { s - js_ntt_prime } else { s }
}

@[inline]
fn js_ntt_sub(a u64, b u64) u64 {
	return if a >= b { a - b } else { a - b + js_ntt_prime }
}

@[inline]
fn js_ntt_mul(a u64, b u64) u64 {
	hi, lo := bits.mul_64(a, b)
	high := hi >> 32
	mut t := lo - high
	if lo < high {
		t -= js_ntt_epsilon
	}
	low := (hi & js_ntt_epsilon) * js_ntt_epsilon
	mut r := t + low
	if r < low {
		r += js_ntt_epsilon
	}
	return if r >= js_ntt_prime { r - js_ntt_prime } else { r }
}

fn js_ntt_pow(base u64, exponent u64) u64 {
	mut result := u64(1)
	mut b := base
	mut e := exponent
	for e > 0 {
		if e & 1 == 1 {
			result = js_ntt_mul(result, b)
		}
		b = js_ntt_mul(b, b)
		e >>= 1
	}
	return result
}

// js_ntt_roots are the powers of the roots of each stage: the ones of the stage of `half` start at it.
@[direct_array_access]
fn js_ntt_roots(size int) []u64 {
	mut roots := []u64{len: size, init: 1}
	mut half := size / 2
	if half < 1 {
		return roots
	}
	root := js_ntt_pow(js_ntt_root, (u64(1) << 32) / u64(size))
	mut w := u64(1)
	for i in 0 .. half {
		roots[half + i] = w
		w = js_ntt_mul(w, root)
	}
	for half > 1 {
		half /= 2
		for i in 0 .. half {
			roots[half + i] = roots[2 * half + 2 * i]
		}
	}
	return roots
}

// js_ntt_forward is the transform, whose results stay in the order of their reversed bits.
@[direct_array_access]
fn js_ntt_forward(mut a []u64, roots []u64) {
	mut half := a.len / 2
	for half >= 1 {
		for start := 0; start < a.len; start += 2 * half {
			for i in 0 .. half {
				x := a[start + i]
				y := a[start + i + half]
				a[start + i] = js_ntt_add(x, y)
				a[start + i + half] = js_ntt_mul(js_ntt_sub(x, y), roots[half + i])
			}
		}
		half /= 2
	}
}

// js_ntt_backward undoes js_ntt_forward, but for the factor of the size and the order: the item i is
// the one of -i.
@[direct_array_access]
fn js_ntt_backward(mut a []u64, roots []u64) {
	mut half := 1
	for half < a.len {
		for start := 0; start < a.len; start += 2 * half {
			for i in 0 .. half {
				x := a[start + i]
				y := js_ntt_mul(a[start + i + half], roots[half + i])
				a[start + i] = js_ntt_add(x, y)
				a[start + i + half] = js_ntt_sub(x, y)
			}
		}
		half *= 2
	}
}

// js_multiply_words is the product of two numbers written in a base, the lowest digits first.
@[direct_array_access]
fn js_multiply_words(x []u64, y []u64, base u64) []u64 {
	length := x.len + y.len
	if x.len == 0 || y.len == 0 {
		return []u64{}
	}
	mut out := []u64{len: length}
	if x.len < 64 || y.len < 64 {
		for i, a in x {
			mut carry := u64(0)
			for j, b in y {
				value := out[i + j] + a * b + carry
				out[i + j] = value % base
				carry = value / base
			}
			out[i + y.len] = carry
		}
		return out
	}
	mut size := 1
	for size < length {
		size *= 2
	}
	roots := js_ntt_roots(size)
	mut a := []u64{len: size}
	for i, v in x {
		a[i] = v
	}
	js_ntt_forward(mut a, roots)
	if x.data == y.data && x.len == y.len {
		for i in 0 .. size {
			a[i] = js_ntt_mul(a[i], a[i])
		}
	} else {
		mut b := []u64{len: size}
		for i, v in y {
			b[i] = v
		}
		js_ntt_forward(mut b, roots)
		for i in 0 .. size {
			a[i] = js_ntt_mul(a[i], b[i])
		}
	}
	js_ntt_backward(mut a, roots)
	scale := js_ntt_pow(u64(size), js_ntt_prime - 2)
	mut carry := u64(0)
	for i in 0 .. length {
		value := js_ntt_mul(a[if i == 0 { 0 } else { size - i }], scale) + carry
		out[i] = value % base
		carry = value / base
	}
	return out
}

// js_bigint_digits is the decimal digits of a BigInt, with its sign.
fn js_bigint_digits(x big.Integer) string {
	words := js_bigint_limbs(&x)
	if words.len < js_long_bigint {
		return x.str()
	}
	// In base 10^4: each half of the bits apart, the higher one by its power of two.
	mut powers := [][]u64{}
	digits := js_decimal_words(js_bigint_words(x), mut powers)
	mut end := digits.len
	for end > 1 && digits[end - 1] == 0 {
		end--
	}
	mut out := []u8{cap: end * 4 + 1}
	if x.signum < 0 {
		out << `-`
	}
	out << digits[end - 1].str().bytes()
	for i := end - 2; i >= 0; i-- {
		d := digits[i]
		out << u8(`0` + d / 1000)
		out << u8(`0` + d / 100 % 10)
		out << u8(`0` + d / 10 % 10)
		out << u8(`0` + d % 10)
	}
	return out.bytestr()
}

// js_decimal_words writes in base 10^4 a number written in base 2^16; `powers` keeps 2^(16 * 32),
// 2^(16 * 64)… in base 10^4.
fn js_decimal_words(words []u64, mut powers [][]u64) []u64 {
	if words.len <= 32 {
		mut out := []u64{cap: 48}
		for i := words.len - 1; i >= 0; i-- {
			mut carry := words[i]
			for j in 0 .. out.len {
				value := out[j] * 65536 + carry
				out[j] = value % 10000
				carry = value / 10000
			}
			for carry > 0 {
				out << carry % 10000
				carry /= 10000
			}
		}
		return out
	}
	mut half := 32
	mut level := 0
	for half * 2 < words.len {
		half *= 2
		level++
	}
	low := js_decimal_words(words[..half], mut powers)
	high := js_decimal_words(words[half..], mut powers)
	if powers.len == 0 {
		mut first := [u64(1)]
		for _ in 0 .. 32 {
			mut carry := u64(0)
			for j in 0 .. first.len {
				value := first[j] * 65536 + carry
				first[j] = value % 10000
				carry = value / 10000
			}
			for carry > 0 {
				first << carry % 10000
				carry /= 10000
			}
		}
		powers << first
	}
	for powers.len <= level {
		last := powers.last()
		powers << js_strip_words(js_multiply_words(last, last, 10000))
	}
	mut out := js_multiply_words(high, powers[level], 10000)
	mut carry := u64(0)
	for i in 0 .. out.len {
		if i >= low.len && carry == 0 {
			break
		}
		added := if i < low.len { low[i] } else { u64(0) }
		value := out[i] + carry + added
		out[i] = value % 10000
		carry = value / 10000
	}
	for i in out.len .. low.len {
		out << low[i]
	}
	return js_strip_words(out)
}

fn js_strip_words(words []u64) []u64 {
	mut end := words.len
	for end > 0 && words[end - 1] == 0 {
		end--
	}
	return words[..end].clone()
}

// stv_bigint_bitwise ports `&`, `|` and `^` on BigInts, which work on infinite two's complement.
// math.big works on magnitudes: with a = x or ~x and b = y or ~y, whichever is not negative,
// each case is an operation on a and b (~v = -v - 1).
fn stv_bigint_bitwise(operator string, x big.Integer, y big.Integer) big.Integer {
	x_negative := x.signum < 0
	y_negative := y.signum < 0
	a := if x_negative { x.bitwise_com() } else { x }
	b := if y_negative { y.bitwise_com() } else { y }
	match operator {
		'&' {
			if !x_negative && !y_negative {
				return a.bitwise_and(b)
			}
			if x_negative && y_negative {
				// ~a & ~b = ~(a | b)
				return a.bitwise_or(b).bitwise_com()
			}
			// ~a & b = b - (a & b), and a & ~b = a - (a & b).
			return if x_negative { b - a.bitwise_and(b) } else { a - a.bitwise_and(b) }
		}
		'|' {
			if !x_negative && !y_negative {
				return a.bitwise_or(b)
			}
			if x_negative && y_negative {
				// ~a | ~b = ~(a & b)
				return a.bitwise_and(b).bitwise_com()
			}
			// ~a | b = ~(a & ~b) = ~(a - (a & b)), and a | ~b = ~(b - (a & b)).
			return if x_negative {
				(a - a.bitwise_and(b)).bitwise_com()
			} else {
				(b - a.bitwise_and(b)).bitwise_com()
			}
		}
		else {
			// ~a ^ b = ~(a ^ b), and ~a ^ ~b = a ^ b.
			r := a.bitwise_xor(b)
			return if x_negative != y_negative { r.bitwise_com() } else { r }
		}
	}
}
