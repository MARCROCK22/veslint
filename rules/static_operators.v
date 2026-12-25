module rules

import math
import math.big

// The conversions and the operators of JavaScript on the values of static_value.v (ToPrimitive,
// ToString, ToNumber, ToNumeric, ToPropertyKey, IsLooselyEqual, the arithmetic of numbers and
// BigInts), with the methods and the symbols that drive them (@@toPrimitive, toString, valueOf).
// They are methods of the realm of the evaluation; the functions without one, for the rules that
// read a value, make a realm of their own.

// js_max_bigint_bits is V8's BigInt::kMaxLengthBits: a BigInt of more bits is a RangeError.
const js_max_bigint_bits = u64(1) << 30

// to_primitive ports ToPrimitive: the hint is `default`, `string` or `number`; none for a
// TypeError and for what a method throws.
fn (mut r JsRealm) to_primitive(v JsAny, hint string) ?JsAny {
	if !stv_is_object(v) {
		return if v.kind == .hole_ { JsAny{} } else { v }
	}
	exotic := r.get(v, js_key_to_primitive)?
	if !stv_is_nullish(exotic) {
		result := r.call(exotic, v, [js_any_text(hint)])?
		return if stv_is_object(result) { none } else { result }
	}
	return r.ordinary_to_primitive(v, hint)
}

// ordinary_to_primitive ports OrdinaryToPrimitive: valueOf then toString, or toString first for
// the hint `string`.
fn (mut r JsRealm) ordinary_to_primitive(v JsAny, hint string) ?JsAny {
	for name in if hint == 'string' { ['toString', 'valueOf'] } else { ['valueOf', 'toString'] } {
		method := r.get(v, name)?
		if method.kind != .function_ {
			continue
		}
		result := r.call(method, v, [])?
		if !stv_is_object(result) {
			return result
		}
	}
	return none
}

// to_string ports ToString: the string as a value; none for a symbol (a TypeError).
fn (mut r JsRealm) to_string(v JsAny) ?JsAny {
	match v.kind {
		.string_ { return v }
		.undefined_, .hole_ { return js_any_text('undefined') }
		.null_ { return js_any_text('null') }
		.boolean_ { return js_any_text(if v.boolean { 'true' } else { 'false' }) }
		.number_ { return js_any_text(js_number_to_string(v.number)) }
		.bigint_ { return js_any_text(js_bigint_text(v)) }
		.symbol_ { return none }
		else { return r.to_string(r.to_primitive(v, 'string')?) }
	}
}

// to_units is ToString as units, to_text as a V string.
fn (mut r JsRealm) to_units(v JsAny) ?[]u16 {
	return js_units(r.to_string(v)?)
}

fn (mut r JsRealm) to_text(v JsAny) ?string {
	return js_string_text(r.to_string(v)?)
}

// to_key ports ToPropertyKey.
fn (mut r JsRealm) to_key(v JsAny) ?string {
	p := r.to_primitive(v, 'string')?
	if p.kind == .symbol_ {
		return p.symbol.key
	}
	return stv_key_string(r.to_units(p)?)
}

// to_numeric ports ToNumeric: a number or a BigInt.
fn (mut r JsRealm) to_numeric(v JsAny) ?JsAny {
	p := r.to_primitive(v, 'number')?
	if p.kind == .bigint_ {
		return p
	}
	return js_any_number(r.to_number(p)?)
}

// to_number ports ToNumber; none for a BigInt or a symbol (a TypeError).
fn (mut r JsRealm) to_number(v JsAny) ?f64 {
	match v.kind {
		.undefined_, .hole_ {
			return math.nan()
		}
		.null_ {
			return 0
		}
		.boolean_ {
			return if v.boolean { 1 } else { 0 }
		}
		.number_ {
			return v.number
		}
		.string_ {
			return js_string_to_number(js_string_text(v))
		}
		.bigint_, .symbol_ {
			return none
		}
		else {
			return r.to_number(r.to_primitive(v, 'number')?)
		}
	}
}

// to_integer ports ToIntegerOrInfinity.
fn (mut r JsRealm) to_integer(v JsAny) ?f64 {
	n := r.to_number(v)?
	if math.is_nan(n) {
		return 0
	}
	if math.is_inf(n, 0) {
		return n
	}
	return math.trunc(n) + 0
}

// stv_to_string is ToString for a value that a rule reads.
fn stv_to_string(v JsAny) ?[]u16 {
	mut r := JsRealm{}
	return r.to_units(v)
}

fn stv_to_number(v JsAny) ?f64 {
	mut r := JsRealm{}
	return r.to_number(v)
}

fn stv_to_numeric(v JsAny) ?JsAny {
	mut r := JsRealm{}
	return r.to_numeric(v)
}

// stv_binary_operation is an operator for a value that a rule reads.
fn stv_binary_operation(operator string, a JsAny, b JsAny) ?JsAny {
	mut r := JsRealm{}
	return r.binary(operator, a, b)
}

fn stv_numeric_operation(operator string, a JsAny, b JsAny) ?JsAny {
	mut r := JsRealm{}
	return r.numeric(operator, a, b)
}

// js_bigint_text is the decimal digits of a BigInt.
fn js_bigint_text(v JsAny) string {
	return js_bigint_digits(*v.bigint)
}

// js_bigint_is_zero: the BigInt is 0n.
fn js_bigint_is_zero(v JsAny) bool {
	return v.bigint.signum == 0
}

// stv_to_boolean ports ToBoolean.
fn stv_to_boolean(v JsAny) bool {
	return match v.kind {
		.undefined_, .null_, .hole_ { false }
		.boolean_ { v.boolean }
		.number_ { v.number != 0 && !math.is_nan(v.number) }
		.string_ { js_string_length(v) > 0 }
		.bigint_ { !js_bigint_is_zero(v) }
		else { true }
	}
}

fn stv_typeof(v JsAny) string {
	return match v.kind {
		.undefined_, .hole_ { 'undefined' }
		.boolean_ { 'boolean' }
		.number_ { 'number' }
		.string_ { 'string' }
		.bigint_ { 'bigint' }
		.symbol_ { 'symbol' }
		.function_ { 'function' }
		else { 'object' }
	}
}

// stv_strict_equal ports IsStrictlyEqual.
fn stv_strict_equal(a JsAny, b JsAny) bool {
	if stv_is_object(a) || stv_is_object(b) {
		return stv_is_object(a) && stv_is_object(b) && stv_same_object(a, b)
	}
	if js_is_undefined(a) || js_is_undefined(b) {
		return js_is_undefined(a) && js_is_undefined(b)
	}
	if a.kind != b.kind {
		return false
	}
	return match a.kind {
		.boolean_ { a.boolean == b.boolean }
		.number_ { a.number == b.number }
		.string_ { js_string_equal(a, b) }
		.bigint_ { *a.bigint == *b.bigint }
		.symbol_ { stv_same_symbol(a, b) }
		else { true }
	}
}

// stv_same_value_zero ports SameValueZero (Array.prototype.includes, Map and Set).
fn stv_same_value_zero(a JsAny, b JsAny) bool {
	if a.kind == .number_ && b.kind == .number_ && math.is_nan(a.number) && math.is_nan(b.number) {
		return true
	}
	return stv_strict_equal(a, b)
}

// stv_same_value ports SameValue (Object.is): NaN is NaN and +0 is not -0.
fn stv_same_value(a JsAny, b JsAny) bool {
	if a.kind == .number_ && b.kind == .number_ && a.number == 0 && b.number == 0 {
		return math.signbit(a.number) == math.signbit(b.number)
	}
	return stv_same_value_zero(a, b)
}

// loose_equal ports IsLooselyEqual; none when ToPrimitive throws.
fn (mut r JsRealm) loose_equal(a JsAny, b JsAny) ?bool {
	if stv_is_object(a) && stv_is_object(b) {
		return stv_same_object(a, b)
	}
	if stv_is_nullish(a) || stv_is_nullish(b) {
		return stv_is_nullish(a) && stv_is_nullish(b)
	}
	x := r.to_primitive(a, 'default')?
	y := r.to_primitive(b, 'default')?
	if stv_is_nullish(x) || stv_is_nullish(y) {
		return stv_is_nullish(x) && stv_is_nullish(y)
	}
	if x.kind == y.kind {
		return stv_strict_equal(x, y)
	}
	if x.kind == .symbol_ || y.kind == .symbol_ {
		return false
	}
	if x.kind == .boolean_ {
		return r.loose_equal(js_any_number(if x.boolean { 1 } else { 0 }), y)
	}
	if y.kind == .boolean_ {
		return r.loose_equal(x, js_any_number(if y.boolean { 1 } else { 0 }))
	}
	if x.kind == .bigint_ || y.kind == .bigint_ {
		n, other := if x.kind == .bigint_ { x, y } else { y, x }
		if other.kind == .string_ {
			m := js_string_to_bigint(js_string_text(other)) or { return false }
			return *n.bigint == m
		}
		return js_compare_bigint_number(*n.bigint, other.number) or { return false } == 0
	}
	// A number and a string.
	return r.to_number(x)? == r.to_number(y)?
}

// less_than ports IsLessThan for two primitives: -1 when `a` is less, 0 when it is not, 1 when a
// NaN makes it undefined.
fn (mut r JsRealm) less_than(a JsAny, b JsAny) ?int {
	if a.kind == .string_ && b.kind == .string_ {
		return if js_string_compare(a, b) < 0 { -1 } else { 0 }
	}
	if a.kind == .bigint_ && b.kind == .string_ {
		n := js_string_to_bigint(js_string_text(b)) or { return 1 }
		return if *a.bigint < n { -1 } else { 0 }
	}
	if a.kind == .string_ && b.kind == .bigint_ {
		n := js_string_to_bigint(js_string_text(a)) or { return 1 }
		return if n < *b.bigint { -1 } else { 0 }
	}
	x := r.to_numeric(a)?
	y := r.to_numeric(b)?
	if x.kind == .bigint_ && y.kind == .bigint_ {
		return if *x.bigint < *y.bigint { -1 } else { 0 }
	}
	if x.kind == .bigint_ {
		order := js_compare_bigint_number(*x.bigint, y.number) or { return 1 }
		return if order < 0 { -1 } else { 0 }
	}
	if y.kind == .bigint_ {
		order := js_compare_bigint_number(*y.bigint, x.number) or { return 1 }
		return if order > 0 { -1 } else { 0 }
	}
	if math.is_nan(x.number) || math.is_nan(y.number) {
		return 1
	}
	return if x.number < y.number { -1 } else { 0 }
}

// binary applies a binary operator; none when it throws, and for `in` and `instanceof`.
fn (mut r JsRealm) binary(operator string, a JsAny, b JsAny) ?JsAny {
	match operator {
		'===' {
			return js_any_bool(stv_strict_equal(a, b))
		}
		'!==' {
			return js_any_bool(!stv_strict_equal(a, b))
		}
		'==' {
			return js_any_bool(r.loose_equal(a, b)?)
		}
		'!=' {
			return js_any_bool(!r.loose_equal(a, b)?)
		}
		'<', '>', '<=', '>=' {
			x := r.to_primitive(a, 'number')?
			y := r.to_primitive(b, 'number')?
			// `a > b` is `b < a`, and `a <= b` that `b < a` is false, not undefined.
			return js_any_bool(match operator {
				'<' { r.less_than(x, y)? == -1 }
				'>' { r.less_than(y, x)? == -1 }
				'<=' { r.less_than(y, x)? == 0 }
				else { r.less_than(x, y)? == 0 }
			})
		}
		'+' {
			x := r.to_primitive(a, 'default')?
			y := r.to_primitive(b, 'default')?
			if x.kind == .string_ || y.kind == .string_ {
				left := r.to_string(x)?
				return js_concat(left, r.to_string(y)?)
			}
			return r.numeric(operator, x, y)
		}
		'-', '*', '/', '%', '**', '<<', '>>', '>>>', '&', '|', '^' {
			return r.numeric(operator, a, b)
		}
		else {
			return none
		}
	}
}

// numeric applies an arithmetic, shift or bitwise operator.
fn (mut r JsRealm) numeric(operator string, a JsAny, b JsAny) ?JsAny {
	x := r.to_numeric(a)?
	y := r.to_numeric(b)?
	if x.kind != y.kind {
		return none
	}
	if x.kind == .bigint_ {
		return js_any_bigint(js_bigint_operation(operator, *x.bigint, *y.bigint)?)
	}
	p := x.number
	q := y.number
	return js_any_number(match operator {
		'+' { p + q }
		'-' { p - q }
		'*' { p * q }
		'/' { p / q }
		'%' { stv_remainder(p, q) }
		'**' { stv_power(p, q) }
		'<<' { f64(stv_to_int32(p) << (stv_to_uint32(q) & 31)) }
		'>>' { f64(stv_to_int32(p) >> (stv_to_uint32(q) & 31)) }
		'>>>' { f64(stv_to_uint32(p) >> (stv_to_uint32(q) & 31)) }
		'&' { f64(stv_to_int32(p) & stv_to_int32(q)) }
		'|' { f64(stv_to_int32(p) | stv_to_int32(q)) }
		else { f64(stv_to_int32(p) ^ stv_to_int32(q)) }
	})
}

// negate is `-v`, complement `~v`.
fn (mut r JsRealm) negate(v JsAny) ?JsAny {
	p := r.to_numeric(v)?
	return if p.kind == .bigint_ { js_any_bigint(p.bigint.neg()) } else { js_any_number(-p.number) }
}

fn (mut r JsRealm) complement(v JsAny) ?JsAny {
	p := r.to_numeric(v)?
	return if p.kind == .bigint_ {
		js_any_bigint(p.bigint.neg() - big.one_int)
	} else {
		js_any_number(f64(~stv_to_int32(p.number)))
	}
}

// stv_bigint_to_number ports Number(bigint): the nearest double, ties to even.
fn stv_bigint_to_number(v JsAny) ?f64 {
	n := *v.bigint
	if n.bit_len() > 1100 {
		return if n.signum < 0 { math.inf(-1) } else { math.inf(1) }
	}
	value := integer_to_f64(n.abs())
	return if n.signum < 0 { -value } else { value }
}

// to_bigint ports ToBigInt; none for its TypeError and for the SyntaxError of a string that is not
// an integer.
fn (mut r JsRealm) to_bigint(v JsAny) ?JsAny {
	p := r.to_primitive(v, 'number')?
	match p.kind {
		.bigint_ { return p }
		.boolean_ { return js_any_bigint(if p.boolean { big.one_int } else { big.zero_int }) }
		.string_ { return js_any_bigint(js_string_to_bigint(js_string_text(p))?) }
		else { return none }
	}
}

// stv_remainder is JavaScript's `%` (the sign of the dividend, like C's fmod).
fn stv_remainder(p f64, q f64) f64 {
	if math.is_nan(p) || math.is_nan(q) || math.is_inf(p, 0) || q == 0 {
		return math.nan()
	}
	if math.is_inf(q, 0) || p == 0 {
		return p
	}
	return math.fmod(p, q)
}

// stv_power is Number::exponentiate as V8 computes it, for `**` and for Math.pow: it differs from
// C's pow with NaN and ±1 ** ±Infinity, and V8 does not call pow for the exponents 2 and 0.5,
// where the C library's result may be one unit in the last place away.
fn stv_power(p f64, q f64) f64 {
	if math.is_nan(q) {
		return math.nan()
	}
	if q == 0 {
		return 1
	}
	if (p == 1 || p == -1) && math.is_inf(q, 0) {
		return math.nan()
	}
	if q == 2 {
		return p * p
	}
	if q == 0.5 {
		// V8's sqrt(p + 0), and Infinity for both infinities: +0 for -0, where sqrt keeps the sign.
		if math.is_inf(p, 0) {
			return math.inf(1)
		}
		if p == 0 {
			return 0
		}
		return math.sqrt(p)
	}
	return math.pow(p, q)
}

fn stv_to_uint32(x f64) u32 {
	if math.is_nan(x) || math.is_inf(x, 0) {
		return 0
	}
	t := math.trunc(x)
	m := math.fmod(t, 4294967296.0)
	return u32(i64(if m < 0 { m + 4294967296.0 } else { m }))
}

fn stv_to_int32(x f64) i32 {
	return i32(stv_to_uint32(x))
}

// stv_number_to_bigint ports NumberToBigInt: the exact value of an integral number; none for the
// RangeError of any other one.
fn stv_number_to_bigint(x f64) ?big.Integer {
	if math.is_nan(x) || math.is_inf(x, 0) || x != math.trunc(x) {
		return none
	}
	if x == 0 {
		return big.zero_int
	}
	bits := math.f64_bits(math.abs(x))
	biased := int((bits >> 52) & 0x7ff)
	fraction := bits & 0xfffffffffffff
	mantissa := if biased == 0 { fraction } else { fraction | (u64(1) << 52) }
	exponent := if biased == 0 { -1074 } else { biased - 1075 }
	mut value := big.integer_from_u64(mantissa)
	value = if exponent >= 0 {
		value.left_shift(u32(exponent))
	} else {
		value.right_shift(u32(-exponent))
	}
	return if x < 0 { value.neg() } else { value }
}
