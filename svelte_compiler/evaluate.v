module svelte_compiler

import jsregexp
import math
import svelte

// phases/scope.js: the Evaluation class (Scope.evaluate): the values an expression may have, as
// far as the compiler works them out.

enum EvalKind as u8 {
	undefined
	null_
	boolean
	number
	string
	bigint
	// object: a regular expression literal (`n`: its node).
	object
	// The symbols: UNKNOWN, NUMBER, STRING and FUNCTION.
	unknown
	any_number
	any_string
	function
}

struct EvalValue {
	kind EvalKind
	b    bool
	n    f64
	s    string
}

// same is a Set's equality, with -0 apart (NEGATIVE_ZERO).
fn (a EvalValue) same(b EvalValue) bool {
	if a.kind != b.kind {
		return false
	}
	return match a.kind {
		.boolean { a.b == b.b }
		.number {
			(a.n == b.n && math.signbit(a.n) == math.signbit(b.n))
				|| (math.is_nan(a.n) && math.is_nan(b.n))
		}
		.string, .bigint { a.s == b.s }
		.object { a.n == b.n }
		else { true }
	}
}

@[heap]
struct Evaluation {
mut:
	values    &EvalSet = unsafe { nil }
	is_known  bool     = true
	is_string bool     = true
	is_number bool     = true
	value     EvalValue
}

@[heap]
struct EvalSet {
mut:
	list []EvalValue
}

fn (mut s EvalSet) add(v EvalValue) {
	for x in s.list {
		if x.same(v) {
			return
		}
	}
	s.list << v
}

fn (mut s EvalSet) add_all(o &EvalSet) {
	for v in o.list.clone() {
		s.add(v)
	}
}

fn eval_bool(b bool) EvalValue {
	return EvalValue{
		kind: .boolean
		b:    b
	}
}

fn eval_num(n f64) EvalValue {
	return EvalValue{
		kind: .number
		n:    n
	}
}

fn eval_str(s string) EvalValue {
	return EvalValue{
		kind: .string
		s:    s
	}
}

const eval_unknown = EvalValue{
	kind: .unknown
}
const eval_any_number = EvalValue{
	kind: .any_number
}
const eval_any_string = EvalValue{
	kind: .any_string
}

fn (v EvalValue) truthy() bool {
	return match v.kind {
		.undefined, .null_ { false }
		.boolean { v.b }
		.number { v.n != 0 && !math.is_nan(v.n) }
		.string { v.s != '' }
		.bigint { v.s != '0' }
		else { true }
	}
}

fn (v EvalValue) nullish() bool {
	return v.kind in [.undefined, .null_]
}

// to_number is ToNumber (none: it throws).
fn (v EvalValue) to_number() ?f64 {
	return match v.kind {
		.undefined { math_nan }
		.null_ { 0.0 }
		.boolean {
			if v.b { 1.0 } else { 0.0 }
		}
		.number { v.n }
		.string { js_to_number(v.s) }
		.object { math_nan }
		else { none }
	}
}

fn (v EvalValue) to_str() string {
	return match v.kind {
		.undefined { 'undefined' }
		.null_ { 'null' }
		.boolean {
			if v.b { 'true' } else { 'false' }
		}
		.number { svelte.js_number_string(v.n) }
		else { v.s }
	}
}

// evaluate is Scope.evaluate.
fn (mut z Analyzer) evaluate(scope int, expression int) &Evaluation {
	mut values := &EvalSet{}
	return z.evaluate_into(scope, expression, mut values)
}

fn (mut z Analyzer) evaluate_into(scope int, expression int, mut values EvalSet) &Evaluation {
	if current := z.current_evaluations[expression] {
		return current
	}
	mut ev := &Evaluation{
		values: unsafe { &values }
	}
	z.current_evaluations[expression] = ev
	z.evaluate_node(scope, expression, mut values)
	for v in values.list {
		ev.value = v
		if v.kind !in [.string, .any_string] {
			ev.is_string = false
		}
		if v.kind !in [.number, .any_number] {
			ev.is_number = false
		}
	}
	if values.list.len > 1 || ev.value.kind in [.unknown, .any_number, .any_string, .function] {
		ev.is_known = false
	}
	z.current_evaluations.delete(expression)
	return ev
}

fn (mut z Analyzer) evaluate_node(scope int, e int, mut values EvalSet) {
	t := z.t
	match t.typ(e) {
		'Literal' {
			values.add(match t.lit_kind(e) {
				.string {
					eval_str(t.text(e, .value))
				}
				.number {
					eval_num(t.lit_num(e))
				}
				.boolean {
					eval_bool(t.flag(e, .value))
				}
				.null_ {
					EvalValue{
						kind: .null_
					}
				}
				.bigint {
					EvalValue{
						kind: .bigint
						s:    t.text(e, .bigint)
					}
				}
				.regexp {
					EvalValue{
						kind: .object
						n:    e
						s:    t.lit_string(e)
					}
				}
			})
		}
		'Identifier' {
			name := t.name(e)
			binding := z.s.get(scope, name)
			if binding >= 0 {
				b := z.s.bindings[binding]
				if z.get_rune(b.initial, scope) == '\$props.id' {
					values.add(eval_any_string)
					return
				}
				initial_type := t.typ(b.initial)
				if initial_type == 'EachBlock' && t.text(b.initial, .index) == name {
					values.add(eval_any_number)
					return
				}
				if initial_type != 'SnippetBlock' && !b.updated() && b.initial >= 0
					&& b.kind !in ['prop', 'rest_prop', 'bindable_prop'] {
					z.evaluate_into(b.scope, b.initial, mut values)
					return
				}
			} else if name == 'undefined' {
				values.add(EvalValue{})
				return
			}
			values.add(eval_unknown)
		}
		'BinaryExpression' {
			a := z.evaluate(scope, t.get(e, .left))
			b := z.evaluate(scope, t.get(e, .right))
			op := t.text(e, .operator)
			if a.is_known && b.is_known {
				values.add(eval_binary(op, a.value, b.value))
				return
			}
			match op {
				'!=', '!==', '<', '<=', '>', '>=', '==', '===', 'in', 'instanceof' {
					values.add(eval_bool(true))
					values.add(eval_bool(false))
				}
				'%', '&', '*', '**', '-', '/', '<<', '>>', '>>>', '^', '|' {
					values.add(eval_any_number)
				}
				'+' {
					if a.is_string || b.is_string {
						values.add(eval_any_string)
					} else if a.is_number && b.is_number {
						values.add(eval_any_number)
					} else {
						values.add(eval_any_string)
						values.add(eval_any_number)
					}
				}
				else {
					values.add(eval_unknown)
				}
			}
		}
		'ConditionalExpression' {
			test := z.evaluate(scope, t.get(e, .test))
			consequent := z.evaluate(scope, t.get(e, .consequent))
			alternate := z.evaluate(scope, t.get(e, .alternate))
			if test.is_known {
				values.add_all(if test.value.truthy() {
					consequent.values
				} else {
					alternate.values
				})
			} else {
				values.add_all(consequent.values)
				values.add_all(alternate.values)
			}
		}
		'LogicalExpression' {
			a := z.evaluate(scope, t.get(e, .left))
			b := z.evaluate(scope, t.get(e, .right))
			if a.is_known {
				keeps_left := match t.text(e, .operator) {
					'&&' { !a.value.truthy() }
					'||' { a.value.truthy() }
					else { !a.value.nullish() }
				}
				if keeps_left {
					values.add(a.value)
				} else if b.is_known {
					values.add(b.value)
				} else {
					values.add_all(b.values)
				}
				return
			}
			values.add_all(a.values)
			values.add_all(b.values)
		}
		'UnaryExpression' {
			argument := z.evaluate(scope, t.get(e, .argument))
			op := t.text(e, .operator)
			if argument.is_known {
				values.add(eval_unary(op, argument.value))
				return
			}
			match op {
				'!', 'delete' {
					values.add(eval_bool(false))
					values.add(eval_bool(true))
				}
				'+', '-', '~' {
					values.add(eval_any_number)
				}
				'typeof' {
					values.add(eval_any_string)
				}
				'void' {
					values.add(EvalValue{})
				}
				else {
					values.add(eval_unknown)
				}
			}
		}
		'CallExpression' {
			z.evaluate_call(scope, e, mut values)
		}
		'TemplateLiteral' {
			quasis := t.list(e, .quasis)
			mut result := if quasis.len > 0 { t.text(quasis[0], .cooked) } else { '' }
			for i, expression in t.list(e, .expressions) {
				v := z.evaluate(scope, expression)
				if !v.is_known {
					values.add(eval_any_string)
					break
				}
				result += v.value.to_str() + t.text(quasis[i + 1], .cooked)
			}
			values.add(eval_str(result))
		}
		'MemberExpression' {
			if c := eval_constants[z.get_global_keypath(e, scope)] {
				values.add(eval_num(c))
			} else {
				values.add(eval_unknown)
			}
		}
		'ArrowFunctionExpression', 'FunctionExpression', 'FunctionDeclaration' {
			values.add(EvalValue{
				kind: .function
			})
		}
		else {
			values.add(eval_unknown)
		}
	}
}

fn (mut z Analyzer) evaluate_call(scope int, e int, mut values EvalSet) {
	t := z.t
	keypath := z.get_global_keypath(t.get(e, .callee), scope)
	args := t.list(e, .arguments)
	if keypath != '' && is_rune(keypath) {
		arg := if args.len > 0 { args[0] } else { -1 }
		match keypath {
			'\$state', '\$state.raw', '\$state.deep', '\$derived.deep', '\$derived' {
				if arg >= 0 {
					z.evaluate_into(scope, arg, mut values)
				} else {
					values.add(EvalValue{})
				}
			}
			'\$props.id' {
				values.add(eval_any_string)
			}
			'\$effect.tracking' {
				values.add(eval_bool(false))
				values.add(eval_bool(true))
			}
			'\$derived.by' {
				body := t.get(arg, .body)
				if t.typ(arg) == 'ArrowFunctionExpression' && t.typ(body) != 'BlockStatement' {
					z.evaluate_into(scope, body, mut values)
				} else {
					values.add(eval_unknown)
				}
			}
			else {
				values.add(eval_unknown)
			}
		}
		return
	}
	if keypath in eval_globals && !args.any(t.typ(it) == 'SpreadElement') {
		mut known := true
		mut vals := []EvalValue{}
		for arg in args {
			v := z.evaluate(scope, arg)
			known = known && v.is_known
			vals << v.value
		}
		// (`Math.f16round` is missing in the Node.js versions before 24.)
		if known && keypath !in ['BigInt', 'Math.random', 'Math.f16round'] {
			values.add(eval_global(keypath, vals))
		} else {
			values.add(if keypath.starts_with('String') { eval_any_string } else { eval_any_number })
		}
		return
	}
	values.add(eval_unknown)
}

const eval_globals = ['BigInt', 'Math.min', 'Math.max', 'Math.random', 'Math.floor', 'Math.f16round',
	'Math.round', 'Math.abs', 'Math.acos', 'Math.asin', 'Math.atan', 'Math.atan2', 'Math.ceil',
	'Math.cos', 'Math.sin', 'Math.tan', 'Math.exp', 'Math.log', 'Math.pow', 'Math.sqrt', 'Math.clz32',
	'Math.imul', 'Math.sign', 'Math.log10', 'Math.log2', 'Math.log1p', 'Math.expm1', 'Math.cosh',
	'Math.sinh', 'Math.tanh', 'Math.acosh', 'Math.asinh', 'Math.atanh', 'Math.trunc', 'Math.fround',
	'Math.cbrt', 'Number', 'Number.isInteger', 'Number.isFinite', 'Number.isNaN', 'Number.isSafeInteger',
	'Number.parseFloat', 'Number.parseInt', 'String', 'String.fromCharCode', 'String.fromCodePoint']

const eval_constants = {
	'Math.PI':      3.141592653589793
	'Math.E':       2.718281828459045
	'Math.LN10':    2.302585092994046
	'Math.LN2':     0.6931471805599453
	'Math.LOG10E':  0.4342944819032518
	'Math.LOG2E':   1.4426950408889634
	'Math.SQRT2':   1.4142135623730951
	'Math.SQRT1_2': 0.7071067811865476
}

// eval_uint32 is ToUint32.
fn eval_uint32(n f64) u32 {
	if math.is_nan(n) || math.is_inf(n, 0) {
		return 0
	}
	m := math.fmod(math.trunc(n), 4294967296.0)
	return u32(if m < 0 { m + 4294967296.0 } else { m })
}

fn eval_pow(a f64, b f64) f64 {
	if math.is_nan(b) || ((a == 1 || a == -1) && math.is_inf(b, 0)) {
		return math_nan
	}
	return math.pow(a, b)
}

fn eval_strict_equal(a EvalValue, b EvalValue) bool {
	return if a.kind == .number && b.kind == .number { a.n == b.n } else { a.same(b) }
}

fn eval_loose_equal(a EvalValue, b EvalValue) bool {
	if a.kind == b.kind {
		return eval_strict_equal(a, b)
	}
	if a.nullish() || b.nullish() {
		return a.nullish() && b.nullish()
	}
	if (a.kind == .object && b.kind == .string) || (a.kind == .string && b.kind == .object) {
		return a.s == b.s
	}
	x := a.to_number() or { return false }
	y := b.to_number() or { return false }
	return x == y
}

// eval_binary is evaluate_operation(binary[op], a, b).
fn eval_binary(op string, a EvalValue, b EvalValue) EvalValue {
	match op {
		'===' { return eval_bool(eval_strict_equal(a, b)) }
		'!==' { return eval_bool(!eval_strict_equal(a, b)) }
		'==' { return eval_bool(eval_loose_equal(a, b)) }
		'!=' { return eval_bool(!eval_loose_equal(a, b)) }
		// The right side is not an object, or not a function: they throw.
		'in', 'instanceof' { return eval_unknown }
		else {}
	}

	a_text := a.kind in [.string, .object]
	b_text := b.kind in [.string, .object]
	if op == '+' && (a_text || b_text) {
		return eval_str(a.to_str() + b.to_str())
	}
	if a_text && b_text {
		match op {
			'<' { return eval_bool(a.s < b.s) }
			'<=' { return eval_bool(a.s <= b.s) }
			'>' { return eval_bool(a.s > b.s) }
			'>=' { return eval_bool(a.s >= b.s) }
			else {}
		}
	}
	x := a.to_number() or { return eval_unknown }
	y := b.to_number() or { return eval_unknown }
	return match op {
		'<' { eval_bool(x < y) }
		'<=' { eval_bool(x <= y) }
		'>' { eval_bool(x > y) }
		'>=' { eval_bool(x >= y) }
		'+' { eval_num(x + y) }
		'-' { eval_num(x - y) }
		'*' { eval_num(x * y) }
		'/' { eval_num(x / y) }
		'%' { eval_num(math.fmod(x, y)) }
		'**' { eval_num(eval_pow(x, y)) }
		'&' { eval_num(f64(int(eval_uint32(x) & eval_uint32(y)))) }
		'|' { eval_num(f64(int(eval_uint32(x) | eval_uint32(y)))) }
		'^' { eval_num(f64(int(eval_uint32(x) ^ eval_uint32(y)))) }
		'<<' { eval_num(f64(int(eval_uint32(x) << (eval_uint32(y) & 31)))) }
		'>>' { eval_num(f64(int(eval_uint32(x)) >> (eval_uint32(y) & 31))) }
		'>>>' { eval_num(f64(eval_uint32(x) >> (eval_uint32(y) & 31))) }
		else { eval_unknown }
	}
}

// eval_unary is evaluate_operation(unary[op], v).
fn eval_unary(op string, v EvalValue) EvalValue {
	match op {
		'!' {
			return eval_bool(!v.truthy())
		}
		'typeof' {
			return eval_str(match v.kind {
				.undefined { 'undefined' }
				.boolean { 'boolean' }
				.number { 'number' }
				.string { 'string' }
				.bigint { 'bigint' }
				else { 'object' }
			})
		}
		'void' {
			return EvalValue{}
		}
		'delete' {
			return eval_bool(true)
		}
		else {}
	}

	n := v.to_number() or { return eval_unknown }
	return match op {
		'-' { eval_num(-n) }
		'+' { eval_num(n) }
		'~' { eval_num(f64(int(~eval_uint32(n)))) }
		else { eval_unknown }
	}
}

// eval_global is evaluate_operation(fn, ...args) for a function of `globals`.
fn eval_global(name string, args []EvalValue) EvalValue {
	first := if args.len > 0 { args[0] } else { EvalValue{} }
	match name {
		'String' {
			return eval_str(if args.len > 0 { first.to_str() } else { '' })
		}
		'Number.isInteger', 'Number.isSafeInteger' {
			ok := first.kind == .number && math.trunc(first.n) == first.n
				&& !math.is_inf(first.n, 0)
			return eval_bool(ok && (name == 'Number.isInteger'
				|| math.abs(first.n) <= 9007199254740991.0))
		}
		'Number.isFinite' {
			return eval_bool(first.kind == .number && !math.is_nan(first.n)
				&& !math.is_inf(first.n, 0))
		}
		'Number.isNaN' {
			return eval_bool(first.kind == .number && math.is_nan(first.n))
		}
		'Number.parseFloat' {
			return eval_num(eval_parse_float(first.to_str()))
		}
		else {}
	}

	mut nums := []f64{}
	for i, a in args {
		if name == 'Number.parseInt' && i == 0 {
			nums << 0
			continue
		}
		n := a.to_number() or { return eval_unknown }
		nums << n
	}
	match name {
		'Number' {
			return eval_num(if nums.len > 0 { nums[0] } else { 0.0 })
		}
		'Number.parseInt' {
			return eval_num(eval_parse_int(first.to_str(), if nums.len > 1 {
				int(eval_uint32(nums[1]))
			} else {
				0
			}))
		}
		'Math.min', 'Math.max' {
			mut r := if name == 'Math.min' { math_inf } else { -math_inf }
			for n in nums {
				if math.is_nan(n) || math.is_nan(r) {
					r = math_nan
				} else if (name == 'Math.min' && n < r) || (name == 'Math.max' && n > r) {
					r = n
				} else if n == 0 && r == 0 && math.signbit(n) == (name == 'Math.min') {
					r = n
				}
			}
			return eval_num(r)
		}
		'String.fromCharCode', 'String.fromCodePoint' {
			mut rs := []rune{}
			for n in nums {
				if name == 'String.fromCodePoint' {
					if n != math.trunc(n) || n < 0 || n > 0x10ffff {
						return eval_unknown
					}
					rs << rune(u32(n))
				} else {
					rs << rune(eval_uint32(n) & 0xffff)
				}
			}
			return eval_str(jsregexp.string_of_runes(rs))
		}
		else {}
	}

	x := if nums.len > 0 { nums[0] } else { math_nan }
	y := if nums.len > 1 { nums[1] } else { math_nan }
	return eval_num(match name {
		'Math.floor' { math.floor(x) }
		'Math.round' { eval_round(x) }
		'Math.abs' { math.abs(x) }
		'Math.acos' { math.acos(x) }
		'Math.asin' { math.asin(x) }
		'Math.atan' { math.atan(x) }
		'Math.atan2' { math.atan2(x, y) }
		'Math.ceil' { math.ceil(x) }
		'Math.cos' { math.cos(x) }
		'Math.sin' { math.sin(x) }
		'Math.tan' { math.tan(x) }
		'Math.exp' { math.exp(x) }
		'Math.log' { math.log(x) }
		'Math.pow' { eval_pow(x, y) }
		'Math.sqrt' { math.sqrt(x) }
		'Math.clz32' { f64(eval_clz32(eval_uint32(x))) }
		'Math.imul' { f64(int(eval_uint32(x) * eval_uint32(y))) }
		'Math.sign' { eval_sign(x) }
		'Math.log10' { math.log10(x) }
		'Math.log2' { math.log2(x) }
		'Math.log1p' { math.log1p(x) }
		'Math.expm1' { math.expm1(x) }
		'Math.cosh' { math.cosh(x) }
		'Math.sinh' { math.sinh(x) }
		'Math.tanh' { math.tanh(x) }
		'Math.acosh' { math.acosh(x) }
		'Math.asinh' { math.asinh(x) }
		'Math.atanh' { math.atanh(x) }
		'Math.trunc' { math.trunc(x) }
		'Math.fround' { f64(f32(x)) }
		'Math.cbrt' { math.cbrt(x) }
		else { math_nan }
	})
}

fn eval_round(x f64) f64 {
	if math.is_nan(x) || math.is_inf(x, 0) || x == math.trunc(x) {
		return x
	}
	low := math.floor(x)
	return math.copysign(if x - low >= 0.5 { low + 1 } else { low }, x)
}

fn eval_sign(x f64) f64 {
	return if x == 0 || math.is_nan(x) { x } else { math.copysign(1.0, x) }
}

fn eval_clz32(n u32) int {
	mut k := 0
	for k < 32 && n & (u32(1) << (31 - k)) == 0 {
		k++
	}
	return k
}

// eval_parse_int is parseInt(text, radix).
fn eval_parse_int(text string, radix int) f64 {
	mut s := svelte.js_trim(text)
	negative := s.starts_with('-')
	if negative || s.starts_with('+') {
		s = s[1..]
	}
	mut base := radix
	if (base == 0 || base == 16) && (s.starts_with('0x') || s.starts_with('0X')) {
		base = 16
		s = s[2..]
	}
	if base == 0 {
		base = 10
	}
	if base < 2 || base > 36 {
		return math_nan
	}
	mut n := 0.0
	mut digits := 0
	for c in s {
		d := if c >= `0` && c <= `9` {
			int(c - `0`)
		} else if c >= `a` && c <= `z` {
			int(c - `a`) + 10
		} else if c >= `A` && c <= `Z` {
			int(c - `A`) + 10
		} else {
			99
		}
		if d >= base {
			break
		}
		n = n * base + d
		digits++
	}
	if digits == 0 {
		return math_nan
	}
	return if negative { -n } else { n }
}

// eval_parse_float is parseFloat(text).
fn eval_parse_float(text string) f64 {
	s := svelte.js_trim(text)
	mut i := 0
	if i < s.len && s[i] in [`+`, `-`] {
		i++
	}
	if s[i..].starts_with('Infinity') {
		return if s[0] == `-` { -math_inf } else { math_inf }
	}
	mut digits := 0
	for i < s.len && s[i].is_digit() {
		i++
		digits++
	}
	if i < s.len && s[i] == `.` {
		i++
		for i < s.len && s[i].is_digit() {
			i++
			digits++
		}
	}
	if digits == 0 {
		return math_nan
	}
	if i < s.len && s[i] in [`e`, `E`] {
		mut k := i + 1
		if k < s.len && s[k] in [`+`, `-`] {
			k++
		}
		if k < s.len && s[k].is_digit() {
			for k < s.len && s[k].is_digit() {
				k++
			}
			i = k
		}
	}
	return js_to_number(s[..i])
}
