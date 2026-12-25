module rules

import jsregexp
import math
import math.big
import sync

// The JavaScript values of static_value.v and the objects behind them: ordinary objects, arrays,
// strings as objects, functions, RegExps, Maps, Sets, Dates and iterators, with their prototypes,
// the attributes of their properties, accessors and symbols as keys (the internal methods of the
// specification: [[GetOwnProperty]], [[DefineOwnProperty]], [[Get]], [[Set]], [[Delete]] and
// [[OwnPropertyKeys]]).
// The builtin objects are the lines of static_builtin_table.v, which is read once, when the first
// one is needed. One that code changes (only a builtin function that another one calls can:
// `[Math].some(Object.freeze)`) is copied into the realm of the evaluation first, so an evaluation
// sees its own changes and no other does; in ESLint they stay for the rest of the process.
// Where JavaScript throws, a function here gives none (what kind of error it is has no part:
// eslint-utils' try/catch takes them all).

// JsAnyKind is the type of a JsAny; from `array_` on, the class of an object.
enum JsAnyKind as u8 {
	undefined_
	null_
	boolean_
	number_
	string_
	bigint_
	symbol_
	hole_ // an array hole (only among the elements of an array)
	array_
	object_ // an ordinary object
	regexp_
	function_
	map_
	set_
	iterator_ // an iterator of an array, a string, a Map or a Set, or an iterator helper
	wrapper_  // the object of a primitive (`new String('a')`, `Object(1)`)
	date_
	weak_map_
	weak_set_
	opaque_ // an object nothing here reads (a Promise, a typed array): only that it is one
}

// JsAny is a JavaScript value.
struct JsAny {
	kind    JsAnyKind
	boolean bool
	builtin int = -1 // a builtin object: its line in the table
	number  f64
	text    &JsText      = unsafe { nil } // a string (static_strings.v)
	symbol  &JsSymbol    = unsafe { nil }
	object  &JsObject    = unsafe { nil } // an object that is not a builtin one
	bigint  &big.Integer = unsafe { nil }
}

// JsSymbol is a symbol by the property key it is.
@[heap]
struct JsSymbol {
	key string
}

// JsRef is an object: one of the heap, or a builtin one by its line in the table; neither is null.
struct JsRef {
	object  &JsObject = unsafe { nil }
	builtin int       = -1
}

// The attributes of a property.
const js_writable = u8(1)
const js_enumerable = u8(2)
const js_configurable = u8(4)
const js_usual = u8(7) // the ones of a property that an assignment makes
const js_method = u8(5) // the ones of a builtin method

@[heap]
struct JsAccessor {
	getter JsAny
	setter JsAny
}

// JsSlot is an own property: its value, or its accessors.
struct JsSlot {
	value    JsAny
	flags    u8
	accessor &JsAccessor = unsafe { nil }
}

// JsDescriptor is a property descriptor, whose fields may be absent.
struct JsDescriptor {
	value      JsAny
	getter     JsAny
	setter     JsAny
	flags      u8 // the attributes that are true
	present    u8 // the attributes that are there
	has_value  bool
	has_getter bool
	has_setter bool
}

// JsObject is an object of the heap.
@[heap]
struct JsObject {
	builtin int = -1 // the copy of a builtin object: its line in the table
mut:
	kind         JsAnyKind
	proto        JsRef
	fixed        bool // not extensible
	shared       bool // the same object in every evaluation of its node (a RegExp literal)
	keys         []string
	slots        []JsSlot
	index        &JsIndex = unsafe { nil } // the places of the keys, when there are many
	elements     []JsAny // an array: its first elements, holes among them
	length       u32     // an array
	length_fixed bool    // its length is not writable
	sparse       bool    // it has indexes among `keys`, all after `elements`
	name         string  // a function: what js_call_builtin calls it; an iterator: what it iterates
	data         &JsData = unsafe { nil }
	// An object not read yet that is the copy of another one: see js_copy.
	origin &JsObject = unsafe { nil }
	copies &JsCopies = unsafe { nil }
}

@[heap]
struct JsIndex {
mut:
	at map[string]int
}

// JsData is what only some classes of objects have.
@[heap]
struct JsData {
mut:
	primitive JsAny // the primitive of a wrapper, the time value of a Date
	regexp    jsregexp.RegexpValue
	matcher   &jsregexp.JsRegex = unsafe { nil }
	// A Map or a Set: its entries in order, with what tells the deleted ones, and the places of
	// the keys once there are many.
	entry_keys   []JsAny
	entry_values []JsAny
	deleted      []bool
	size         int
	places       map[string]int
	hashed       bool
	// An iterator or an iterator helper.
	source     JsAny
	next       JsAny // the `next` of the source of a helper; a flatMap: with `inner`
	inner      JsAny
	inner_next JsAny
	mode       string
	at         f64
	done       bool
	// A bound function, with its target in `source` and its `this` in `inner`; a helper: its
	// callback in `args`.
	args []JsAny
}

// JsCopies are the objects already copied by one use of a constant, by the address of the object
// each one is the copy of: what the constant reaches twice is one object in the copy too.
@[heap]
struct JsCopies {
mut:
	made map[u64]&JsObject
}

// JsRealm is the state of the builtin objects in one evaluation.
@[heap]
struct JsRealm {
mut:
	// The builtin objects that were changed or walked, by their line in the table.
	builtins []&JsObject
	changes  int     // how many times an object that outlives an evaluation of a constant was changed
	symbols  int     // the symbols made
	depth    int     // the calls of builtin functions in progress
	work     i64     // the steps of the loops of builtin functions
	joining  []JsRef // the arrays whose join is in progress
	stack    JsStack
	// The characters of the last string a regular expression was searched in (regexp_input).
	input        &JsText = unsafe { nil }
	input_points bool
	input_chars  []u32
	input_starts []int
}

fn js_any_undefined() JsAny {
	return JsAny{}
}

fn js_any_null() JsAny {
	return JsAny{
		kind: .null_
	}
}

fn js_any_bool(b bool) JsAny {
	return JsAny{
		kind:    .boolean_
		boolean: b
	}
}

fn js_any_number(x f64) JsAny {
	return JsAny{
		kind:   .number_
		number: x
	}
}

fn js_any_string(units []u16) JsAny {
	return JsAny{
		kind: .string_
		text: &JsText{
			length: units.len
			units:  units
		}
	}
}

fn js_any_text(s string) JsAny {
	return js_any_string(utf16_units(s))
}

fn js_any_bigint(n big.Integer) JsAny {
	return JsAny{
		kind:   .bigint_
		bigint: &big.Integer{
			...n
		}
	}
}

fn js_any_hole() JsAny {
	return JsAny{
		kind: .hole_
	}
}

// js_any_function is a builtin function by the name the table gives it.
fn js_any_function(name string) JsAny {
	return js_table_value(js_table().by_name[name] or { return js_function_object(name) })
}

// js_function_object is a function that is not in the table: what `name` does is up to
// js_call_builtin.
fn js_function_object(name string) JsAny {
	return JsAny{
		kind:   .function_
		object: &JsObject{
			kind:  .function_
			name:  name
			proto: js_builtin_ref('Function.prototype')
		}
	}
}

fn js_is_undefined(v JsAny) bool {
	return v.kind == .undefined_ || v.kind == .hole_
}

fn stv_is_nullish(v JsAny) bool {
	return v.kind in [.undefined_, .null_, .hole_]
}

fn stv_is_object(v JsAny) bool {
	return int(v.kind) >= int(JsAnyKind.array_)
}

// Symbols. The key of a symbol starts with a byte no UTF-8 text has: a well-known one is
// js_symbol_prefix and its name (`Symbol.iterator`), one of Symbol.for js_registered_prefix and its
// key, and one of `Symbol()` js_unique_prefix, a number and, after a `:`, its description.
const js_symbol_prefix = u8(0xff)
const js_registered_prefix = u8(0xfe)
const js_unique_prefix = u8(0xfd)

const js_key_iterator = '\xffSymbol.iterator'
const js_key_to_primitive = '\xffSymbol.toPrimitive'
const js_key_to_string_tag = '\xffSymbol.toStringTag'
const js_key_species = '\xffSymbol.species'
const js_key_spreadable = '\xffSymbol.isConcatSpreadable'
const js_key_match = '\xffSymbol.match'
const js_key_match_all = '\xffSymbol.matchAll'
const js_key_replace = '\xffSymbol.replace'
const js_key_search = '\xffSymbol.search'
const js_key_split = '\xffSymbol.split'
const js_key_has_instance = '\xffSymbol.hasInstance'

fn js_key_is_symbol(key string) bool {
	return key.len > 0 && key[0] >= js_unique_prefix
}

fn js_any_symbol(key string) JsAny {
	return JsAny{
		kind:   .symbol_
		symbol: &JsSymbol{
			key: key
		}
	}
}

// js_well_known_symbol is a symbol by its name (`Symbol.iterator`).
fn js_well_known_symbol(name string) JsAny {
	return js_any_symbol([js_symbol_prefix].bytestr() + name)
}

// js_symbol_is_registered: the symbol is one of Symbol.for; js_symbol_description gives its key.
fn js_symbol_is_registered(v JsAny) bool {
	return v.kind == .symbol_ && v.symbol.key[0] == js_registered_prefix
}

// js_symbol_description is the [[Description]] of a symbol; none when it has none.
fn js_symbol_description(v JsAny) ?[]u16 {
	key := v.symbol.key
	if key[0] == js_unique_prefix {
		at := key.index_u8(`:`)
		if at < 0 {
			return none
		}
		return stv_key_units(key[at + 1..])
	}
	return stv_key_units(key[1..])
}

// js_symbol_name is the name of a well-known symbol (`Symbol.iterator`), '' for any other value.
fn js_symbol_name(v JsAny) string {
	return if v.kind == .symbol_ && v.symbol.key[0] == js_symbol_prefix {
		v.symbol.key[1..]
	} else {
		''
	}
}

// stv_symbol_string is SymbolDescriptiveString: `Symbol(` and the description and `)`.
fn stv_symbol_string(v JsAny) []u16 {
	mut out := utf16_units('Symbol(')
	out << js_symbol_description(v) or { []u16{} }
	out << u16(`)`)
	return out
}

// stv_key_string is a property key as a V string that keeps every UTF-16 unit: a surrogate
// without its pair is written like any other code point (three bytes, which UTF-8 does not
// allow), so two keys are the same string only if they are the same units. Such a string is
// only compared and read back with stv_key_units.
fn stv_key_string(units []u16) string {
	if units.all(it < 0x80) {
		return units.map(u8(it)).bytestr()
	}
	mut out := []u8{cap: units.len * 3}
	mut i := 0
	for i < units.len {
		mut code := u32(units[i])
		i++
		if code >= 0xd800 && code <= 0xdbff && i < units.len && units[i] >= 0xdc00
			&& units[i] <= 0xdfff {
			code = 0x10000 + ((code - 0xd800) << 10) + (u32(units[i]) - 0xdc00)
			i++
		}
		if code < 0x80 {
			out << u8(code)
		} else if code < 0x800 {
			out << u8(0xc0 | (code >> 6))
			out << u8(0x80 | (code & 0x3f))
		} else if code < 0x10000 {
			out << u8(0xe0 | (code >> 12))
			out << u8(0x80 | ((code >> 6) & 0x3f))
			out << u8(0x80 | (code & 0x3f))
		} else {
			out << u8(0xf0 | (code >> 18))
			out << u8(0x80 | ((code >> 12) & 0x3f))
			out << u8(0x80 | ((code >> 6) & 0x3f))
			out << u8(0x80 | (code & 0x3f))
		}
	}
	return out.bytestr()
}

// stv_key_units gives back the UTF-16 units of a key of stv_key_string (or of any V string).
fn stv_key_units(key string) []u16 {
	mut out := []u16{cap: key.len}
	mut i := 0
	for i < key.len {
		b := u32(key[i])
		mut code := b
		mut size := 1
		if b >= 0xf0 {
			code = b & 0x07
			size = 4
		} else if b >= 0xe0 {
			code = b & 0x0f
			size = 3
		} else if b >= 0xc0 {
			code = b & 0x1f
			size = 2
		}
		for j in 1 .. size {
			if i + j < key.len {
				code = (code << 6) | (u32(key[i + j]) & 0x3f)
			}
		}
		i += size
		jsregexp.append_utf16(mut out, code)
	}
	return out
}

// js_array_index gives the array index a property key names (`'1'`, not `'01'`), or -1: at most
// 2^32 - 2.
fn js_array_index(key string) i64 {
	if key.len == 0 || key.len > 10 || key[0] < `0` || key[0] > `9` {
		return -1
	}
	if key[0] == `0` {
		return if key.len == 1 { 0 } else { -1 }
	}
	mut n := i64(0)
	for c in key {
		if c < `0` || c > `9` {
			return -1
		}
		n = n * 10 + i64(c - `0`)
	}
	return if n < 4294967295 { n } else { -1 }
}

// js_index_key is the property key of an index of an array-like object (up to 2^53 - 1).
fn js_index_key(i f64) string {
	return i64(i).str()
}

// The table of the builtin objects.

// JsCallRule is what eslint-utils does with the call of a function: nothing (not static), the call
// (callAllowed), or take its first argument as the value (callPassThrough).
enum JsCallRule as u8 {
	none_
	allowed
	pass_through
}

struct JsTableObject {
	name  string
	kind  JsAnyKind
	call  string // a function: its canonical name; '' for what is not one
	build bool   // a constructor
mut:
	rule  JsCallRule
	proto JsRef
	keys  []string
	slots []JsSlot
}

@[heap]
struct JsTable {
mut:
	objects []JsTableObject
	by_name map[string]int
}

const js_table_data = &JsTable{}
const js_table_once = sync.new_once()

fn js_table() &JsTable {
	mut once := js_table_once
	once.do(js_load_table)
	return js_table_data
}

fn js_load_table() {
	unsafe {
		mut t := js_table_data
		t.load()
	}
}

fn js_table_key(text string) string {
	return if text.len > 1 && text[0] == `@` {
		[js_symbol_prefix].bytestr() + 'Symbol.' + text[1..]
	} else {
		text
	}
}

fn js_table_flags(text string) u8 {
	mut flags := u8(0)
	if text.contains('w') {
		flags |= js_writable
	}
	if text.contains('e') {
		flags |= js_enumerable
	}
	if text.contains('c') {
		flags |= js_configurable
	}
	return flags
}

fn (mut t JsTable) load() {
	lines := js_builtin_table.split('\n')
	t.objects = []JsTableObject{cap: lines.len}
	for i, line in lines {
		fields := line.split_nth('|', 4)
		name := fields[0]
		kind := match fields[1] {
			'f', 'c' { JsAnyKind.function_ }
			'a' { JsAnyKind.array_ }
			'w' { JsAnyKind.wrapper_ }
			else { JsAnyKind.object_ }
		}
		t.by_name[name] = i
		t.objects << JsTableObject{
			name:  name
			kind:  kind
			call:  if kind == .function_ { name } else { '' }
			build: fields[1] == 'c'
		}
	}
	for name in stv_call_allowed {
		t.objects[t.by_name[name]].rule = .allowed
	}
	for name in stv_call_pass_through {
		t.objects[t.by_name[name]].rule = .pass_through
	}
	function_prototype := t.by_name['Function.prototype']
	object_prototype := t.by_name['Object.prototype']
	for i, line in lines {
		mut fields := line.split('|')
		mut o := unsafe { &t.objects[i] }
		usual := if o.kind == .function_ && i != function_prototype {
			function_prototype
		} else {
			object_prototype
		}
		o.proto = JsRef{
			builtin: match fields[2] {
				'' { usual }
				'-' { -1 }
				else { fields[2].int() }
			}
		}
		if o.kind == .function_ {
			o.keys << 'length'
			o.slots << JsSlot{
				value: js_any_number(fields[3].f64())
				flags: js_configurable
			}
			o.keys << 'name'
			short := if fields[4] != '' {
				fields[4][1..]
			} else if o.name.ends_with(']') {
				'[' + o.name.all_after_last('[')
			} else {
				o.name.all_after_last('.')
			}
			o.slots << JsSlot{
				value: js_any_text(short)
				flags: js_configurable
			}
		}
		own := fields.last()
		if own == '' {
			continue
		}
		for text in own.split(',') {
			at := text.index_u8(`:`)
			key := js_table_key(text[..at])
			if key == 'length' && o.kind != .function_ {
				// Of Array.prototype and String.prototype, which have it for what they are.
				continue
			}
			mut value := text[at + 1..]
			mut flags := js_method
			if value.contains_u8(`!`) {
				flags = js_table_flags(value.all_after_last('!'))
				value = value.all_before_last('!')
			}
			o.keys << key
			if value in ['G', 'S', 'GS'] {
				if !text.contains('!') {
					flags = js_configurable
				}
				o.slots << JsSlot{
					flags:    flags
					accessor: &JsAccessor{
						getter: if value.contains('G') {
							t.accessor_function('get', o.name, text[..at], function_prototype)
						} else {
							JsAny{}
						}
						setter: if value.contains('S') {
							t.accessor_function('set', o.name, text[..at], function_prototype)
						} else {
							JsAny{}
						}
					}
				}
				continue
			}
			o.slots << JsSlot{
				value: t.value(value)
				flags: flags
			}
		}
	}
}

// accessor_function is a getter or a setter of a builtin object: `get Map.prototype.size`.
fn (t &JsTable) accessor_function(what string, owner string, key string, proto int) JsAny {
	name := if key[0] == `@` {
		'${what} ${owner}[Symbol.${key[1..]}]'
	} else {
		'${what} ${owner}.${key}'
	}
	return JsAny{
		kind:   .function_
		object: &JsObject{
			kind:   .function_
			name:   name
			shared: true
			proto:  JsRef{
				builtin: proto
			}
		}
	}
}

fn (t &JsTable) value(text string) JsAny {
	return match text[0] {
		`#` { t.object(text[1..].int()) }
		`=` { js_any_text(text[1..]) }
		`~` { js_well_known_symbol('Symbol.' + text[1..]) }
		`u` { JsAny{} }
		`n` { js_any_null() }
		`t` { js_any_bool(true) }
		`f` { js_any_bool(false) }
		`N` { js_any_number(math.nan()) }
		`I` { js_any_number(math.inf(1)) }
		else {
			js_any_number(if text == '-Infinity' { math.inf(-1) } else { js_atof64(text) or { 0 } })
		}
	}
}

fn (t &JsTable) object(i int) JsAny {
	return JsAny{
		kind:    t.objects[i].kind
		builtin: i
	}
}

fn js_table_value(i int) JsAny {
	return js_table().object(i)
}

fn js_builtin_ref(name string) JsRef {
	return JsRef{
		builtin: js_table().by_name[name]
	}
}

// js_ref is the object of a value that is one.
fn js_ref(v JsAny) JsRef {
	return JsRef{
		object:  v.object
		builtin: v.builtin
	}
}

fn (ref JsRef) is_null() bool {
	return ref.object == unsafe { nil } && ref.builtin < 0
}

// value is the object as a value, null for no object.
fn (ref JsRef) value() JsAny {
	if ref.object != unsafe { nil } {
		return JsAny{
			kind:   ref.object.kind
			object: ref.object
		}
	}
	return if ref.builtin < 0 { js_any_null() } else { js_table_value(ref.builtin) }
}

fn (ref JsRef) line() int {
	return if ref.object != unsafe { nil } { ref.object.builtin } else { ref.builtin }
}

fn js_same_ref(a JsRef, b JsRef) bool {
	x := a.line()
	y := b.line()
	if x >= 0 || y >= 0 {
		return x == y
	}
	// Their addresses: `==` on references compares what is in the objects.
	return voidptr(a.object) == voidptr(b.object)
}

// stv_same_object: two object values are the same object.
fn stv_same_object(a JsAny, b JsAny) bool {
	return js_same_ref(js_ref(a), js_ref(b))
}

// js_function_name is the canonical name of a builtin function (`String.prototype.slice`), '' for
// another value.
fn js_function_name(v JsAny) string {
	if v.kind != .function_ {
		return ''
	}
	line := js_ref(v).line()
	return if line >= 0 { js_table().objects[line].call } else { v.object.name }
}

// js_call_rule is what eslint-utils does when a value is called.
fn js_call_rule(v JsAny) JsCallRule {
	if v.kind != .function_ {
		return .none_
	}
	line := js_ref(v).line()
	return if line >= 0 { js_table().objects[line].rule } else { .none_ }
}

// stv_same_symbol: two symbols are the same one.
fn stv_same_symbol(a JsAny, b JsAny) bool {
	return a.kind == .symbol_ && b.kind == .symbol_ && a.symbol.key == b.symbol.key
}

// New objects.

fn js_new_object() JsAny {
	return js_object_of(&JsObject{
		kind:  .object_
		proto: js_builtin_ref('Object.prototype')
	})
}

fn js_object_of(o &JsObject) JsAny {
	return JsAny{
		kind:   o.kind
		object: o
	}
}

fn js_new_array(elements []JsAny) JsAny {
	return js_object_of(&JsObject{
		kind:     .array_
		proto:    js_builtin_ref('Array.prototype')
		elements: elements
		length:   u32(elements.len)
	})
}

// js_new_wrapper is ToObject of a primitive.
fn js_new_wrapper(p JsAny) JsAny {
	class := match p.kind {
		.string_ { 'String.prototype' }
		.number_ { 'Number.prototype' }
		.boolean_ { 'Boolean.prototype' }
		.bigint_ { 'BigInt.prototype' }
		else { 'Symbol.prototype' }
	}
	return js_object_of(&JsObject{
		kind:  .wrapper_
		proto: js_builtin_ref(class)
		data:  &JsData{
			primitive: p
		}
	})
}

fn js_new_regexp(value jsregexp.RegexpValue) JsAny {
	return js_object_of(&JsObject{
		kind:  .regexp_
		proto: js_builtin_ref('RegExp.prototype')
		keys:  ['lastIndex']
		slots: [
			JsSlot{
				value: js_any_number(0)
				flags: js_writable
			},
		]
		data:  &JsData{
			regexp: value
		}
	})
}

fn js_new_date(time f64) JsAny {
	return js_object_of(&JsObject{
		kind:  .date_
		proto: js_builtin_ref('Date.prototype')
		data:  &JsData{
			primitive: js_any_number(time)
		}
	})
}

// js_new_result is the result object of an iterator (CreateIterResultObject).
fn js_new_result(value JsAny, done bool) JsAny {
	return js_object_of(&JsObject{
		kind:  .object_
		proto: js_builtin_ref('Object.prototype')
		keys:  ['value', 'done']
		slots: [
			JsSlot{
				value: value
				flags: js_usual
			},
			JsSlot{
				value: js_any_bool(done)
				flags: js_usual
			},
		]
	})
}

// js_regexp is the pattern, the source and the flags of a RegExp.
fn js_regexp(v JsAny) jsregexp.RegexpValue {
	o := js_loaded(v)
	return o.data.regexp
}

// js_loaded is the object of a value that is one of the heap.
fn js_loaded(v JsAny) &JsObject {
	mut o := unsafe { v.object }
	o.load()
	return o
}

// js_elements gives the elements of an array of the heap, with its holes (none for a longer length
// it was given).
fn js_elements(v JsAny) []JsAny {
	if v.kind != .array_ || v.object == unsafe { nil } {
		return []JsAny{}
	}
	return js_loaded(v).elements
}

// js_primitive is the primitive of a wrapper.
fn js_primitive(v JsAny) JsAny {
	if v.builtin >= 0 {
		return match js_table().objects[v.builtin].name {
			'String.prototype' { js_any_string([]u16{}) }
			'Number.prototype' { js_any_number(0) }
			else { js_any_bool(false) }
		}
	}
	o := js_loaded(v)
	if o.builtin >= 0 {
		return js_primitive(JsAny{ kind: .wrapper_, builtin: o.builtin })
	}
	return o.data.primitive
}

// The copies of the value of a constant.

// js_copy is the value of a constant as a new evaluation of its initializer would give it: the
// same primitives, builtin objects and RegExp literals, and new objects for the others. An object
// is only copied when it is read (load): a constant used twice at each of many levels
// (`const a1 = [a0, a0]; const a2 = [a1, a1];`) does not double with each level.
fn js_copy(v JsAny, mut copies JsCopies) JsAny {
	if v.object == unsafe { nil } {
		return v
	}
	copy := js_copy_ref(js_ref(v), mut copies)
	return JsAny{
		...v
		object: copy.object
	}
}

fn js_copy_ref(ref JsRef, mut copies JsCopies) JsRef {
	o := unsafe { ref.object }
	if o == unsafe { nil } || o.shared || o.builtin >= 0 {
		return ref
	}
	address := u64(voidptr(o))
	if made := copies.made[address] {
		return JsRef{
			object: made
		}
	}
	copy := &JsObject{
		kind:   o.kind
		origin: o
		copies: copies
	}
	copies.made[address] = copy
	return JsRef{
		object: copy
	}
}

// load reads the object this one is the copy of, if it is one that was not read yet.
@[inline]
fn (mut o JsObject) load() {
	if o.origin != unsafe { nil } {
		o.load_origin()
	}
}

fn (mut o JsObject) load_origin() {
	mut from := unsafe { o.origin }
	from.load()
	mut copies := unsafe { o.copies }
	o.origin = unsafe { nil }
	o.copies = unsafe { nil }
	o.kind = from.kind
	o.proto = js_copy_ref(from.proto, mut copies)
	o.fixed = from.fixed
	o.keys = from.keys.clone()
	o.slots = []JsSlot{cap: from.slots.len}
	for slot in from.slots {
		o.slots << if slot.accessor == unsafe { nil } {
			JsSlot{
				value: js_copy(slot.value, mut copies)
				flags: slot.flags
			}
		} else {
			JsSlot{
				flags:    slot.flags
				accessor: &JsAccessor{
					getter: js_copy(slot.accessor.getter, mut copies)
					setter: js_copy(slot.accessor.setter, mut copies)
				}
			}
		}
	}
	if from.index != unsafe { nil } {
		o.index = &JsIndex{
			at: from.index.at.clone()
		}
	}
	o.elements = js_copy_all(from.elements, mut copies)
	o.length = from.length
	o.length_fixed = from.length_fixed
	o.sparse = from.sparse
	o.name = from.name
	if from.data != unsafe { nil } {
		d := from.data
		o.data = &JsData{
			primitive:    d.primitive
			regexp:       d.regexp
			matcher:      d.matcher
			entry_keys:   js_copy_all(d.entry_keys, mut copies)
			entry_values: js_copy_all(d.entry_values, mut copies)
			deleted:      d.deleted.clone()
			size:         d.size
			source:       js_copy(d.source, mut copies)
			next:         js_copy(d.next, mut copies)
			inner:        js_copy(d.inner, mut copies)
			inner_next:   js_copy(d.inner_next, mut copies)
			mode:         d.mode
			at:           d.at
			done:         d.done
			args:         js_copy_all(d.args, mut copies)
		}
	}
}

fn js_copy_all(values []JsAny, mut copies JsCopies) []JsAny {
	mut out := []JsAny{cap: values.len}
	for v in values {
		out << js_copy(v, mut copies)
	}
	return out
}

// Properties.

// find is the place of an own key among `keys`, or -1.
fn (o &JsObject) find(key string) int {
	if o.index != unsafe { nil } {
		return o.index.at[key] or { -1 }
	}
	for i, k in o.keys {
		if k == key {
			return i
		}
	}
	return -1
}

fn (mut o JsObject) add_slot(key string, slot JsSlot) {
	o.keys << key
	o.slots << slot
	if o.index != unsafe { nil } {
		o.index.at[key] = o.keys.len - 1
	} else if o.keys.len > 32 {
		o.build_index()
	}
}

fn (mut o JsObject) build_index() {
	mut index := &JsIndex{}
	for i, k in o.keys {
		index.at[k] = i
	}
	o.index = index
}

fn (mut o JsObject) remove_slot(at int) {
	o.keys.delete(at)
	o.slots.delete(at)
	if o.index != unsafe { nil } {
		o.build_index()
	}
}

// own is [[GetOwnProperty]].
fn (o &JsObject) own(key string) ?JsSlot {
	if o.kind == .array_ {
		if key == 'length' {
			return JsSlot{
				value: js_any_number(o.length)
				flags: if o.length_fixed { u8(0) } else { js_writable }
			}
		}
		i := js_array_index(key)
		if i >= 0 && i < o.elements.len {
			e := o.elements[int(i)]
			if e.kind == .hole_ {
				return none
			}
			return JsSlot{
				value: e
				flags: js_usual
			}
		}
	} else if o.kind == .wrapper_ {
		if slot := js_string_slot(js_primitive(js_object_of(o)), key) {
			return slot
		}
	}
	at := o.find(key)
	if at < 0 {
		return none
	}
	return o.slots[at]
}

// js_string_slot is an own property of the object of a string: its length and its units.
fn js_string_slot(s JsAny, key string) ?JsSlot {
	if s.kind != .string_ {
		return none
	}
	if key == 'length' {
		return JsSlot{
			value: js_any_number(js_string_length(s))
		}
	}
	i := js_array_index(key)
	if i < 0 || i >= js_string_length(s) {
		return none
	}
	return JsSlot{
		value: js_any_string([js_string_at(s, int(i))])
		flags: js_enumerable
	}
}

// changed is the copy of a builtin object in this realm.
fn (mut r JsRealm) changed(line int) &JsObject {
	table := js_table()
	if r.builtins.len == 0 {
		r.builtins = []&JsObject{len: table.objects.len, init: unsafe { nil }}
	}
	if r.builtins[line] == unsafe { nil } {
		from := table.objects[line]
		r.builtins[line] = &JsObject{
			builtin: line
			kind:    from.kind
			proto:   from.proto
			keys:    from.keys.clone()
			slots:   from.slots.clone()
			name:    from.call
		}
	}
	return r.builtins[line]
}

// heap is the object of a reference, to be changed.
fn (mut r JsRealm) heap(ref JsRef) &JsObject {
	if ref.object != unsafe { nil } {
		mut o := unsafe { ref.object }
		o.load()
		if o.shared {
			r.changes++
		}
		return o
	}
	r.changes++
	return r.changed(ref.builtin)
}

// own is [[GetOwnProperty]] of an object.
fn (mut r JsRealm) own(ref JsRef, key string) ?JsSlot {
	if ref.object != unsafe { nil } {
		mut o := unsafe { ref.object }
		o.load()
		return o.own(key)
	}
	if r.builtins.len > 0 && r.builtins[ref.builtin] != unsafe { nil } {
		return r.builtins[ref.builtin].own(key)
	}
	from := unsafe { &js_table().objects[ref.builtin] }
	if from.kind == .array_ && key == 'length' {
		return JsSlot{
			value: js_any_number(0)
			flags: js_writable
		}
	}
	if from.kind == .wrapper_ && from.name == 'String.prototype' && key == 'length' {
		return JsSlot{
			value: js_any_number(0)
		}
	}
	for i, k in from.keys {
		if k == key {
			return from.slots[i]
		}
	}
	return none
}

// proto is [[GetPrototypeOf]].
fn (mut r JsRealm) proto(ref JsRef) JsRef {
	if ref.object != unsafe { nil } {
		mut o := unsafe { ref.object }
		o.load()
		return o.proto
	}
	if r.builtins.len > 0 && r.builtins[ref.builtin] != unsafe { nil } {
		return r.builtins[ref.builtin].proto
	}
	return js_table().objects[ref.builtin].proto
}

fn (mut r JsRealm) is_extensible(ref JsRef) bool {
	if ref.object != unsafe { nil } {
		mut o := unsafe { ref.object }
		o.load()
		return !o.fixed
	}
	return r.builtins.len == 0 || r.builtins[ref.builtin] == unsafe { nil }
		|| !r.builtins[ref.builtin].fixed
}

// find is the property of an object or of the first of its prototypes that has it.
fn (mut r JsRealm) find(start JsRef, key string) ?JsSlot {
	mut ref := start
	for !ref.is_null() {
		if slot := r.own(ref, key) {
			return slot
		}
		ref = r.proto(ref)
	}
	return none
}

fn (mut r JsRealm) has(v JsAny, key string) bool {
	r.find(js_ref(v), key) or { return false }
	return true
}

// js_proto_of_primitive is the prototype where a property of a primitive is looked for.
fn js_proto_of_primitive(v JsAny) JsRef {
	return js_builtin_ref(match v.kind {
		.string_ { 'String.prototype' }
		.number_ { 'Number.prototype' }
		.boolean_ { 'Boolean.prototype' }
		.bigint_ { 'BigInt.prototype' }
		else { 'Symbol.prototype' }
	})
}

// get is `v[key]`: none for the TypeError of undefined and null, and for what a getter throws.
fn (mut r JsRealm) get(v JsAny, key string) ?JsAny {
	if stv_is_nullish(v) {
		return none
	}
	mut ref := js_ref(v)
	if !stv_is_object(v) {
		if slot := js_string_slot(v, key) {
			return slot.value
		}
		ref = js_proto_of_primitive(v)
	}
	slot := r.find(ref, key) or { return JsAny{} }
	return r.slot_value(slot, v)
}

fn (mut r JsRealm) slot_value(slot JsSlot, receiver JsAny) ?JsAny {
	if slot.accessor == unsafe { nil } {
		return slot.value
	}
	if slot.accessor.getter.kind != .function_ {
		return JsAny{}
	}
	return r.call(slot.accessor.getter, receiver, [])
}

// get_at is `v[i]`.
fn (mut r JsRealm) get_at(v JsAny, i f64) ?JsAny {
	if v.kind == .array_ && v.object != unsafe { nil } {
		o := js_loaded(v)
		if i < o.elements.len {
			e := o.elements[int(i)]
			if e.kind != .hole_ {
				return e
			}
		}
	}
	return r.get(v, js_index_key(i))
}

fn (mut r JsRealm) has_at(v JsAny, i f64) bool {
	if v.kind == .array_ && v.object != unsafe { nil } {
		o := js_loaded(v)
		if i < o.elements.len && o.elements[int(i)].kind != .hole_ {
			return true
		}
	}
	return r.has(v, js_index_key(i))
}

// length_of ports LengthOfArrayLike.
fn (mut r JsRealm) length_of(v JsAny) ?f64 {
	if v.kind == .array_ && v.object != unsafe { nil } {
		return f64(js_loaded(v).length)
	}
	length := r.to_integer(r.get(v, 'length')?)?
	return if length <= 0 { 0.0 } else { math.min(length, 9007199254740991.0) }
}

// set is [[Set]]: false when the property cannot be written, none for what a setter throws.
fn (mut r JsRealm) set(target JsAny, key string, value JsAny, receiver JsAny) ?bool {
	mut ref := js_ref(target)
	if !stv_is_object(target) {
		ref = js_proto_of_primitive(target)
	}
	for !ref.is_null() {
		slot := r.own(ref, key) or {
			ref = r.proto(ref)
			continue
		}
		if slot.accessor != unsafe { nil } {
			if slot.accessor.setter.kind != .function_ {
				return false
			}
			r.call(slot.accessor.setter, receiver, [value])?
			return true
		}
		if slot.flags & js_writable == 0 {
			return false
		}
		break
	}
	if !stv_is_object(receiver) {
		return false
	}
	if old := r.own(js_ref(receiver), key) {
		if old.accessor != unsafe { nil } || old.flags & js_writable == 0 {
			return false
		}
		return r.define(receiver, key, JsDescriptor{ value: value, has_value: true })
	}
	return r.define(receiver, key, js_data_descriptor(value, js_usual))
}

// put is `v[key] = value` in strict code.
fn (mut r JsRealm) put(v JsAny, key string, value JsAny) ?JsAny {
	if stv_is_nullish(v) || !r.set(v, key, value, v)? {
		return none
	}
	return value
}

fn js_data_descriptor(value JsAny, flags u8) JsDescriptor {
	return JsDescriptor{
		value:     value
		has_value: true
		flags:     flags
		present:   js_usual
	}
}

// create is CreateDataPropertyOrThrow.
fn (mut r JsRealm) create(v JsAny, key string, value JsAny) ? {
	if v.kind == .array_ && v.object != unsafe { nil } {
		mut o := js_loaded(v)
		if !o.fixed && !o.sparse && !o.length_fixed && js_array_index(key) == o.elements.len
			&& o.length == u32(o.elements.len) {
			o.elements << value
			o.length++
			return
		}
	}
	if !r.define(v, key, js_data_descriptor(value, js_usual))? {
		return none
	}
}

// define is [[DefineOwnProperty]]: false when it is not allowed, none for the RangeError of the
// length of an array.
fn (mut r JsRealm) define(v JsAny, key string, d JsDescriptor) ?bool {
	mut o := r.heap(js_ref(v))
	if o.kind == .array_ {
		if key == 'length' {
			return r.define_length(mut o, d)
		}
		i := js_array_index(key)
		if i >= 0 {
			if i >= o.length && o.length_fixed {
				return false
			}
			if !o.define_index(i, key, d) {
				return false
			}
			if i >= o.length {
				o.length = u32(i + 1)
			}
			return true
		}
	}
	return o.define(key, d)
}

// define_index defines an index of an array.
fn (mut o JsObject) define_index(i i64, key string, d JsDescriptor) bool {
	usual := d.has_value && d.present == js_usual && d.flags == js_usual
	if i < o.elements.len {
		at := int(i)
		old := o.elements[at]
		if old.kind != .hole_ {
			if d.has_value && !d.has_getter && !d.has_setter && d.flags & d.present == d.present {
				o.elements[at] = d.value
				return true
			}
		} else if usual {
			if o.fixed {
				return false
			}
			o.elements[at] = d.value
			return true
		}
		o.scatter()
		return o.define(key, d)
	}
	if usual && !o.sparse && !o.fixed && i - o.elements.len < 1024 {
		for o.elements.len < i {
			o.elements << js_any_hole()
		}
		o.elements << d.value
		return true
	}
	o.sparse = true
	return o.define(key, d)
}

// scatter makes the elements of an array properties like any other, each with its attributes.
fn (mut o JsObject) scatter() {
	elements := o.elements
	o.elements = []JsAny{}
	o.sparse = true
	for i, e in elements {
		if e.kind != .hole_ {
			o.add_slot(i.str(), JsSlot{
				value: e
				flags: js_usual
			})
		}
	}
}

// define_length ports ArraySetLength.
fn (mut r JsRealm) define_length(mut o JsObject, d JsDescriptor) ?bool {
	mut length := f64(o.length)
	if d.has_value {
		length = f64(stv_to_uint32(r.to_number(d.value)?))
		if length != r.to_number(d.value)? {
			return none
		}
	}
	if d.has_getter || d.has_setter || d.flags & (js_configurable | js_enumerable) != 0 {
		return false
	}
	if o.length_fixed && (length != f64(o.length) || d.flags & js_writable != 0) {
		return false
	}
	mut whole := true
	if length < f64(o.length) {
		if o.elements.len > int(math.min(length, f64(max_i32))) {
			o.elements = o.elements[..int(length)].clone()
		}
		if o.sparse {
			// From the last one, up to one that cannot be deleted.
			mut indexes := o.keys.map(js_array_index(it)).filter(f64(it) >= length)
			indexes.sort(a > b)
			for i in indexes {
				at := o.find(i.str())
				if o.slots[at].flags & js_configurable == 0 {
					length = f64(i + 1)
					whole = false
					break
				}
				o.remove_slot(at)
			}
		}
	}
	o.length = u32(length)
	if d.present & js_writable != 0 && d.flags & js_writable == 0 {
		o.length_fixed = true
	}
	return whole
}

// define ports ValidateAndApplyPropertyDescriptor.
fn (mut o JsObject) define(key string, d JsDescriptor) bool {
	old := o.own(key) or {
		if o.fixed {
			return false
		}
		if d.has_getter || d.has_setter {
			o.add_slot(key, JsSlot{
				flags:    d.flags & (js_enumerable | js_configurable)
				accessor: &JsAccessor{
					getter: d.getter
					setter: d.setter
				}
			})
		} else {
			o.add_slot(key, JsSlot{
				value: d.value
				flags: d.flags
			})
		}
		return true
	}
	is_accessor := old.accessor != unsafe { nil }
	wants_accessor := d.has_getter || d.has_setter
	wants_data := d.has_value || d.present & js_writable != 0
	if old.flags & js_configurable == 0 {
		if d.flags & js_configurable != 0 {
			return false
		}
		if d.present & js_enumerable != 0 && (d.flags ^ old.flags) & js_enumerable != 0 {
			return false
		}
		if (wants_accessor && !is_accessor) || (wants_data && is_accessor) {
			return false
		}
		if is_accessor {
			if (d.has_getter && !stv_same_value(d.getter, old.accessor.getter))
				|| (d.has_setter && !stv_same_value(d.setter, old.accessor.setter)) {
				return false
			}
		} else if old.flags & js_writable == 0 {
			if d.flags & js_writable != 0 || (d.has_value && !stv_same_value(d.value, old.value)) {
				return false
			}
		}
	}
	at := o.find(key)
	if at < 0 {
		// The length or a unit of the object of a string, which stays as it is.
		return true
	}
	mut flags := (old.flags & ~d.present) | d.flags
	if wants_accessor {
		o.slots[at] = JsSlot{
			flags:    flags & ~js_writable
			accessor: &JsAccessor{
				getter: if d.has_getter {
					d.getter
				} else if is_accessor {
					old.accessor.getter
				} else {
					JsAny{}
				}
				setter: if d.has_setter {
					d.setter
				} else if is_accessor {
					old.accessor.setter
				} else {
					JsAny{}
				}
			}
		}
		return true
	}
	if is_accessor && !wants_data {
		o.slots[at] = JsSlot{
			flags:    flags
			accessor: old.accessor
		}
		return true
	}
	if is_accessor && d.present & js_writable == 0 {
		flags &= ~js_writable
	}
	o.slots[at] = JsSlot{
		value: if d.has_value { d.value } else { old.value }
		flags: flags
	}
	return true
}

// delete is [[Delete]].
fn (mut r JsRealm) delete(v JsAny, key string) bool {
	slot := r.own(js_ref(v), key) or { return true }
	if slot.flags & js_configurable == 0 {
		return false
	}
	mut o := r.heap(js_ref(v))
	if o.kind == .array_ {
		i := js_array_index(key)
		if i >= 0 && i < o.elements.len {
			o.elements[int(i)] = js_any_hole()
			return true
		}
	}
	o.remove_slot(o.find(key))
	return true
}

// remove is DeletePropertyOrThrow.
fn (mut r JsRealm) remove(v JsAny, key string) ? {
	if !r.delete(v, key) {
		return none
	}
}

// own_keys is [[OwnPropertyKeys]]: the indexes in order, the other strings and the symbols.
fn (mut r JsRealm) own_keys(v JsAny) []string {
	ref := js_ref(v)
	mut keys := []string{}
	mut out := []string{}
	mut length := false
	if ref.object == unsafe { nil } && (r.builtins.len == 0
		|| r.builtins[ref.builtin] == unsafe { nil }) {
		from := unsafe { &js_table().objects[ref.builtin] }
		keys = from.keys.clone()
		length = from.kind == .array_ || from.name == 'String.prototype'
	} else {
		o := if ref.object != unsafe { nil } { js_loaded(v) } else { r.builtins[ref.builtin] }
		keys = o.keys.clone()
		if o.kind == .array_ {
			length = true
			for i, e in o.elements {
				if e.kind != .hole_ {
					out << i.str()
				}
			}
		} else if o.kind == .wrapper_ {
			s := js_primitive(js_object_of(o))
			if s.kind == .string_ {
				length = true
				for i in 0 .. js_string_length(s) {
					out << i.str()
				}
			}
		}
	}
	mut indexes := []i64{}
	for key in keys {
		i := js_array_index(key)
		if i >= 0 {
			indexes << i
		}
	}
	if indexes.len > 0 {
		indexes.sort()
		for i in indexes {
			out << i.str()
		}
	}
	if length {
		out << 'length'
	}
	for key in keys {
		if !js_key_is_symbol(key) && (indexes.len == 0 || js_array_index(key) < 0) {
			out << key
		}
	}
	for key in keys {
		if js_key_is_symbol(key) {
			out << key
		}
	}
	return out
}

// enumerable gives the own enumerable properties with a string key, in order, reading each value
// (EnumerableOwnProperties).
fn (mut r JsRealm) enumerable(v JsAny) ?([]string, []JsAny) {
	mut keys := []string{}
	mut values := []JsAny{}
	for key in r.own_keys(v) {
		if js_key_is_symbol(key) {
			continue
		}
		slot := r.own(js_ref(v), key) or { continue }
		if slot.flags & js_enumerable != 0 {
			keys << key
			values << r.slot_value(slot, v)?
		}
	}
	return keys, values
}

// stv_own_enumerable gives the own enumerable properties with a string key of a value that a rule
// reads; none of a primitive that is not a string.
fn stv_own_enumerable(v JsAny) ?([]string, []JsAny) {
	mut r := JsRealm{}
	return r.enumerable(js_to_object(v)?)
}

// js_to_object is ToObject.
fn js_to_object(v JsAny) ?JsAny {
	if stv_is_nullish(v) {
		return none
	}
	return if stv_is_object(v) { v } else { js_new_wrapper(v) }
}

// set_proto is [[SetPrototypeOf]] (OrdinarySetPrototypeOf, and Object.prototype never changes).
fn (mut r JsRealm) set_proto(v JsAny, proto JsAny) bool {
	ref := js_ref(v)
	wanted := if proto.kind == .null_ { JsRef{} } else { js_ref(proto) }
	old := r.proto(ref)
	if (old.is_null() && wanted.is_null())
		|| (!old.is_null() && !wanted.is_null() && js_same_ref(old, wanted)) {
		return true
	}
	if !r.is_extensible(ref) || js_same_ref(ref, js_builtin_ref('Object.prototype')) {
		return false
	}
	mut p := wanted
	for !p.is_null() {
		if js_same_ref(p, ref) {
			return false
		}
		p = r.proto(p)
	}
	mut o := r.heap(ref)
	o.proto = wanted
	return true
}

// set_integrity is SetIntegrityLevel after [[PreventExtensions]], which no object here refuses.
fn (mut r JsRealm) set_integrity(v JsAny, frozen bool) {
	mut o := r.heap(js_ref(v))
	o.fixed = true
	if o.kind == .array_ {
		if o.elements.len > 0 {
			o.scatter()
		}
		if frozen {
			o.length_fixed = true
		}
	}
	for i, slot in o.slots {
		mut flags := slot.flags & ~js_configurable
		if frozen && slot.accessor == unsafe { nil } {
			flags &= ~js_writable
		}
		o.slots[i] = JsSlot{
			...slot
			flags: flags
		}
	}
}

// has_integrity is TestIntegrityLevel.
fn (mut r JsRealm) has_integrity(v JsAny, frozen bool) bool {
	if r.is_extensible(js_ref(v)) {
		return false
	}
	for key in r.own_keys(v) {
		slot := r.own(js_ref(v), key) or { continue }
		if slot.flags & js_configurable != 0 {
			return false
		}
		if frozen && slot.accessor == unsafe { nil } && slot.flags & js_writable != 0 {
			return false
		}
	}
	return true
}

// stv_has_property: `key in v`, for a value that a rule reads.
fn stv_has_property(v JsAny, key string) bool {
	mut r := JsRealm{}
	return stv_is_object(v) && r.has(v, key)
}

// stv_in_object_prototype: Object.prototype has the property.
fn stv_in_object_prototype(name string) bool {
	mut r := JsRealm{}
	r.own(js_builtin_ref('Object.prototype'), name) or { return false }
	return true
}
