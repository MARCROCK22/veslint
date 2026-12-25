module rules

import math
import math.big

// The builtin functions of static_value.v, called as JavaScript calls them: by eslint-utils (the ones
// of its callAllowed) and by one another (a callback, the `toString` of an object, the `next` of an
// iterator), which can be any function of the table. Here, the call itself, the functions of Object,
// Reflect, Function, Symbol, BigInt, Boolean and Number, and the global ones; the others are in
// static_array.v, static_string.v, static_regexp.v, static_collections.v, static_json.v and
// static_date.v.
// None is an exception. It is also what the few functions give whose result cannot be told, which
// make the value not static: `Function` with a source text (it compiles JavaScript), and what writes
// a number or a date for the locale of the machine (toLocaleString), except as a callback.
// A Promise, a Proxy, a typed array or a buffer is only an object here (`opaque_`): no expression
// reaches one to read it, since eslint-utils calls none of the functions that make them, and what
// a callback returns is only asked whether it is true.

// js_max_calls bounds the builtin functions that call one another, where V8's stack overflows: only
// a conversion that converts its own object again gets here (`({ toString: ''.trim }) + ''`).
const js_max_calls = 12000

fn C.__builtin_frame_address(level u32) voidptr

// JsStack tells how much of the stack of the thread the calls in progress take.
struct JsStack {
mut:
	base  u64
	limit u64
}

// js_stack_first is what the calls may take of the stack they start on, of which others already use
// a part; js_stack_next, of the one of a new thread (8 MB).
const js_stack_first = u64(1) << 19
const js_stack_next = u64(5) << 20

// is_low: the calls have taken their part of the stack.
fn (mut s JsStack) is_low() bool {
	here := u64(C.__builtin_frame_address(0))
	if s.base == 0 {
		s.base = here
		s.limit = js_stack_first
		return false
	}
	used := if here > s.base { here - s.base } else { s.base - here }
	return used > s.limit
}

// start is the state of a stack from its first call on.
fn (s JsStack) start() JsStack {
	return JsStack{
		base:  u64(C.__builtin_frame_address(0))
		limit: js_stack_next
	}
}

@[heap]
struct JsJob {
	f    JsAny
	this JsAny
	args []JsAny
mut:
	realm &JsRealm
	value JsAny
	done  bool
}

fn js_run_job(j &JsJob) {
	mut job := unsafe { j }
	job.realm.stack = job.realm.stack.start()
	job.value = job.realm.call_here(job.f, job.this, job.args) or { return }
	job.done = true
}

fn js_arg(args []JsAny, i int) JsAny {
	return if i < args.len { args[i] } else { JsAny{} }
}

// call calls a function; none when it throws, and for a value that is not a function.
fn (mut r JsRealm) call(f JsAny, this JsAny, args []JsAny) ?JsAny {
	if f.kind != .function_ || r.depth > js_max_calls {
		return none
	}
	r.depth++
	if r.stack.is_low() {
		// The calls go on in the stack of a new thread, which this one waits for.
		stack := r.stack
		mut job := &JsJob{
			f:     f
			this:  this
			args:  args
			realm: unsafe { r }
		}
		t := spawn js_run_job(job)
		t.wait()
		r.stack = stack
		r.depth--
		return if job.done { job.value } else { none }
	}
	value := r.call_here(f, this, args) or {
		r.depth--
		return none
	}
	r.depth--
	return value
}

fn (mut r JsRealm) call_here(f JsAny, this JsAny, args []JsAny) ?JsAny {
	name := js_function_name(f)
	if name == 'bound' {
		d := js_loaded(f).data
		mut all := d.args.clone()
		all << args
		return r.call(d.source, d.inner, all)
	}
	if name == 'Function.prototype' {
		return JsAny{}
	}
	if name.starts_with('get ') || name.starts_with('set ') {
		return r.accessor_function(name, this, js_arg(args, 0))
	}
	if at := name.index('.prototype') {
		if name.len > at + 10 {
			method := name[at + 10..].trim_left('.')
			match name[..at] {
				'Array' { return r.array_method(method, this, args) }
				'String' { return r.string_method(method, this, args) }
				'RegExp' { return r.regexp_method(method, this, args) }
				'Object' { return r.object_method(method, this, args) }
				'Function' { return r.function_method(method, this, args) }
				'Number', 'Boolean', 'BigInt', 'Symbol' {
					return r.primitive_method(name[..at], method, this, args)
				}
				'Date' { return r.date_method(method, this, args) }
				'Map', 'Set' { return r.collection_method(name[..at], method, this, args) }
				'Promise' { return r.promise_method(method, this, args) }
				// They only take an object of their class, which no expression has.
				else { return none }
			}
		}
	}
	if name.starts_with('%') {
		return r.iterator_function(name, this, args)
	}
	at := name.index_u8(`.`)
	if at > 0 {
		member := name[at + 1..]
		match name[..at] {
			'Object' { return r.object_function(member, args) }
			'Reflect' { return r.reflect_function(member, args) }
			'Math' { return r.math_function(member, args) }
			'JSON' { return r.json_function(member, args) }
			'Array' { return r.array_function(member, this, args) }
			'Number' { return js_number_function(member, js_arg(args, 0)) }
			'String' { return r.string_function(member, args) }
			'Date' { return r.date_function(member, args) }
			'BigInt' { return r.bigint_function(member, args) }
			'Symbol' { return r.symbol_function(member, args) }
			'RegExp' { return r.regexp_escape(js_arg(args, 0)) }
			'Map' { return r.group_by(args, true) }
			'Promise' { return r.promise_function(this) }
			'ArrayBuffer' { return js_any_bool(js_arg(args, 0).kind == .opaque_) }
			'Uint8Array', 'TypedArray' { return r.typed_function(member, this, args) }
			else { return none }
		}
	}
	return r.global_function(name, this, args)
}

fn (mut r JsRealm) global_function(name string, this JsAny, args []JsAny) ?JsAny {
	a := js_arg(args, 0)
	match name {
		'Object' {
			return if stv_is_nullish(a) { js_new_object() } else { js_to_object(a)? }
		}
		'Array' {
			return r.new_array_of_length(args)
		}
		'String' {
			if args.len == 0 {
				return js_any_string([])
			}
			return if a.kind == .symbol_ {
				js_any_string(stv_symbol_string(a))
			} else {
				r.to_string(a)?
			}
		}
		'Number' {
			if args.len == 0 {
				return js_any_number(0)
			}
			p := r.to_numeric(a)?
			return if p.kind == .bigint_ { js_any_number(stv_bigint_to_number(p)?) } else { p }
		}
		'Boolean' {
			return js_any_bool(stv_to_boolean(a))
		}
		'BigInt' {
			// NumberToBigInt for a number (a RangeError unless it is an integer).
			p := r.to_primitive(a, 'number')?
			return if p.kind == .number_ {
				js_any_bigint(stv_number_to_bigint(p.number)?)
			} else {
				r.to_bigint(p)?
			}
		}
		'Symbol' {
			r.symbols++
			if js_is_undefined(a) {
				return js_any_symbol([js_unique_prefix].bytestr() + r.symbols.str())
			}
			return js_any_symbol([js_unique_prefix].bytestr() + '${r.symbols}:' + stv_key_string(r.to_units(a)?))
		}
		'Date' {
			return js_any_text(js_date_string(js_date_now()))
		}
		'RegExp' {
			return r.regexp_construct(args, false)
		}
		'Function' {
			// The function of an empty source; any other text would have to be compiled.
			for arg in args {
				if js_string_length(js_trim_string(r.to_string(arg)?, true, true)) > 0 {
					return none
				}
			}
			return js_function_object('Function.prototype')
		}
		'parseInt' {
			input := r.to_string(a)?
			return js_any_number(stv_parse_int(js_units(js_trim_string(input, true, false)), r.to_number(js_arg(args,
				1))?))
		}
		'parseFloat' {
			return js_any_number(stv_parse_float(js_units(js_trim_string(r.to_string(a)?, true, false))))
		}
		'isNaN' {
			return js_any_bool(math.is_nan(r.to_number(a)?))
		}
		'isFinite' {
			n := r.to_number(a)?
			return js_any_bool(!math.is_nan(n) && !math.is_inf(n, 0))
		}
		'encodeURI', 'encodeURIComponent' {
			extra := if name == 'encodeURI' { stv_uri_reserved } else { '' }
			return js_any_string(stv_uri_encode(r.to_units(a)?, extra)?)
		}
		'decodeURI', 'decodeURIComponent' {
			preserve := if name == 'decodeURI' { stv_uri_reserved } else { '' }
			return js_any_string(stv_uri_decode(r.to_units(a)?, preserve)?)
		}
		'escape' {
			return js_any_string(stv_escape(r.to_units(a)?))
		}
		'unescape' {
			return js_any_string(stv_unescape(r.to_units(a)?))
		}
		'isPrototypeOf' {
			return r.object_method('isPrototypeOf', this, args)
		}
		'Iterator' {
			return none
		}
		else {
			// The other constructors (Map, Set, Promise, Proxy, the typed arrays…) need `new`.
			return none
		}
	}
}

// is_constructor: `new f` is possible.
fn js_is_constructor(f JsAny) bool {
	if f.kind != .function_ {
		return false
	}
	line := js_ref(f).line()
	if line >= 0 {
		return js_table().objects[line].build
	}
	return f.object.name == 'bound' && js_is_constructor(js_loaded(f).data.source)
}

// construct is `new f(...args)`, or Reflect.construct with another `new.target`.
fn (mut r JsRealm) construct(f JsAny, args []JsAny, new_target JsAny) ?JsAny {
	if !js_is_constructor(f) || !js_is_constructor(new_target) {
		return none
	}
	name := js_function_name(f)
	if name == 'bound' {
		d := js_loaded(f).data
		mut all := d.args.clone()
		all << args
		return r.construct(d.source, all, if stv_same_object(f, new_target) {
			d.source
		} else {
			new_target
		})
	}
	a := js_arg(args, 0)
	mut value := JsAny{}
	match name {
		'Object' {
			if stv_same_object(f, new_target) {
				return if stv_is_nullish(a) { js_new_object() } else { js_to_object(a)? }
			}
			value = js_new_object()
		}
		'Array' {
			value = r.new_array_of_length(args)?
		}
		'String' {
			value = js_new_wrapper(if args.len == 0 { js_any_string([]) } else { r.to_string(a)? })
		}
		'Number', 'Boolean' {
			value = js_new_wrapper(r.global_function(name, JsAny{}, args)?)
		}
		'Date' {
			value = js_new_date(r.date_construct(args)?)
		}
		'RegExp' {
			value = r.regexp_construct(args, true)?
		}
		'Map', 'Set' {
			value = r.collection_construct(name == 'Map', a)?
		}
		'Promise' {
			if a.kind != .function_ {
				return none
			}
			value = js_new_opaque('Promise.prototype')
		}
		'Function' {
			return r.global_function(name, JsAny{}, args)
		}
		'Proxy' {
			if !stv_is_object(a) || !stv_is_object(js_arg(args, 1)) {
				return none
			}
			return js_new_opaque('Object.prototype')
		}
		else {
			return none
		}
	}
	if !stv_same_object(f, new_target) {
		proto := r.get(new_target, 'prototype')?
		if stv_is_object(proto) {
			mut o := js_loaded(value)
			o.proto = js_ref(proto)
		}
	}
	return value
}

fn js_new_opaque(proto string) JsAny {
	return js_object_of(&JsObject{
		kind:  .opaque_
		proto: js_builtin_ref(proto)
	})
}

// invoke is `v[key](...args)`.
fn (mut r JsRealm) invoke(v JsAny, key string, args []JsAny) ?JsAny {
	return r.call(r.get(v, key)?, v, args)
}

// method is GetMethod: undefined for a property that is undefined or null, none for one that is not
// a function.
fn (mut r JsRealm) method(v JsAny, key string) ?JsAny {
	f := r.get(v, key)?
	if stv_is_nullish(f) {
		return JsAny{}
	}
	return if f.kind == .function_ { f } else { none }
}

// list_of is CreateListFromArrayLike.
fn (mut r JsRealm) list_of(v JsAny) ?[]JsAny {
	if !stv_is_object(v) {
		return none
	}
	length := r.length_of(v)?
	if length > js_max_list {
		return none
	}
	mut out := []JsAny{cap: int(length)}
	for i in 0 .. int(length) {
		out << r.get_at(v, i)?
	}
	return out
}

// js_max_list bounds the arguments of a call and the values of an iteration, where V8 stops too (a
// RangeError for the arguments, the end of its memory for the values).
const js_max_list = f64(1 << 25)

fn js_descriptor_object(slot JsSlot) JsAny {
	mut o := js_new_object()
	mut keys := []string{}
	mut values := []JsAny{}
	if slot.accessor == unsafe { nil } {
		keys << ['value', 'writable']
		values << [slot.value, js_any_bool(slot.flags & js_writable != 0)]
	} else {
		keys << ['get', 'set']
		values << [slot.accessor.getter, slot.accessor.setter]
	}
	keys << ['enumerable', 'configurable']
	values << [js_any_bool(slot.flags & js_enumerable != 0),
		js_any_bool(slot.flags & js_configurable != 0)]
	for i, key in keys {
		o.object.add_slot(key, JsSlot{ value: values[i], flags: js_usual })
	}
	return o
}

// to_descriptor ports ToPropertyDescriptor.
fn (mut r JsRealm) to_descriptor(v JsAny) ?JsDescriptor {
	if !stv_is_object(v) {
		return none
	}
	mut flags := u8(0)
	mut present := u8(0)
	for i, key in ['enumerable', 'configurable', 'writable'] {
		if i == 2 {
			break
		}
		if r.has(v, key) {
			flag := if i == 0 { js_enumerable } else { js_configurable }
			present |= flag
			if stv_to_boolean(r.get(v, key)?) {
				flags |= flag
			}
		}
	}
	has_value := r.has(v, 'value')
	value := if has_value { r.get(v, 'value')? } else { JsAny{} }
	if r.has(v, 'writable') {
		present |= js_writable
		if stv_to_boolean(r.get(v, 'writable')?) {
			flags |= js_writable
		}
	}
	has_getter := r.has(v, 'get')
	getter := if has_getter { r.get(v, 'get')? } else { JsAny{} }
	if getter.kind != .function_ && !js_is_undefined(getter) {
		return none
	}
	has_setter := r.has(v, 'set')
	setter := if has_setter { r.get(v, 'set')? } else { JsAny{} }
	if setter.kind != .function_ && !js_is_undefined(setter) {
		return none
	}
	if (has_getter || has_setter) && (has_value || present & js_writable != 0) {
		return none
	}
	return JsDescriptor{
		value:      value
		getter:     getter
		setter:     setter
		flags:      flags
		present:    present
		has_value:  has_value
		has_getter: has_getter
		has_setter: has_setter
	}
}

fn (mut r JsRealm) define_properties(v JsAny, properties JsAny) ?JsAny {
	from := js_to_object(properties)?
	mut keys := []string{}
	mut descriptors := []JsDescriptor{}
	for key in r.own_keys(from) {
		slot := r.own(js_ref(from), key) or { continue }
		if slot.flags & js_enumerable != 0 {
			keys << key
			descriptors << r.to_descriptor(r.slot_value(slot, from)?)?
		}
	}
	for i, key in keys {
		if !r.define(v, key, descriptors[i])? {
			return none
		}
	}
	return v
}

// key_value is a property key as a value.
fn js_key_value(key string) JsAny {
	return if js_key_is_symbol(key) {
		js_any_symbol(key)
	} else {
		js_any_string(stv_key_units(key))
	}
}

fn (mut r JsRealm) object_function(name string, args []JsAny) ?JsAny {
	a := js_arg(args, 0)
	b := js_arg(args, 1)
	match name {
		'assign' {
			to := js_to_object(a)?
			for i in 1 .. args.len {
				if stv_is_nullish(args[i]) {
					continue
				}
				r.assign(to, js_to_object(args[i])?)?
			}
			return to
		}
		'create' {
			if !stv_is_object(a) && a.kind != .null_ {
				return none
			}
			mut o := js_new_object()
			mut object := unsafe { o.object }
			object.proto = if a.kind == .null_ { JsRef{} } else { js_ref(a) }
			return if js_is_undefined(b) { o } else { r.define_properties(o, b)? }
		}
		'defineProperty' {
			if !stv_is_object(a) {
				return none
			}
			key := r.to_key(b)?
			if !r.define(a, key, r.to_descriptor(js_arg(args, 2))?)? {
				return none
			}
			return a
		}
		'defineProperties' {
			return if stv_is_object(a) { r.define_properties(a, b)? } else { none }
		}
		'getOwnPropertyDescriptor' {
			o := js_to_object(a)?
			slot := r.own(js_ref(o), r.to_key(b)?) or { return JsAny{} }
			return js_descriptor_object(slot)
		}
		'getOwnPropertyDescriptors' {
			o := js_to_object(a)?
			to := js_new_object()
			for key in r.own_keys(o) {
				slot := r.own(js_ref(o), key) or { continue }
				r.create(to, key, js_descriptor_object(slot))?
			}
			return to
		}
		'getOwnPropertyNames', 'getOwnPropertySymbols' {
			o := js_to_object(a)?
			symbols := name == 'getOwnPropertySymbols'
			return js_new_array(r.own_keys(o).filter(js_key_is_symbol(it) == symbols).map(js_key_value(it)))
		}
		'hasOwn' {
			o := js_to_object(a)?
			r.own(js_ref(o), r.to_key(b)?) or { return js_any_bool(false) }
			return js_any_bool(true)
		}
		'is' {
			return js_any_bool(stv_same_value(a, b))
		}
		'freeze', 'seal', 'preventExtensions' {
			if stv_is_object(a) {
				if name == 'preventExtensions' {
					mut o := r.heap(js_ref(a))
					o.fixed = true
				} else {
					r.set_integrity(a, name == 'freeze')
				}
			}
			return a
		}
		'isExtensible' {
			return js_any_bool(stv_is_object(a) && r.is_extensible(js_ref(a)))
		}
		'isFrozen', 'isSealed' {
			return js_any_bool(!stv_is_object(a) || r.has_integrity(a, name == 'isFrozen'))
		}
		'getPrototypeOf' {
			return r.proto(js_ref(js_to_object(a)?)).value()
		}
		'setPrototypeOf' {
			if stv_is_nullish(a) || (!stv_is_object(b) && b.kind != .null_) {
				return none
			}
			return if !stv_is_object(a) || r.set_proto(a, b) { a } else { none }
		}
		'keys', 'values', 'entries' {
			o := js_to_object(a)?
			if name == 'keys' {
				mut keys := []JsAny{}
				for key in r.own_keys(o) {
					slot := r.own(js_ref(o), key) or { continue }
					if slot.flags & js_enumerable != 0 && !js_key_is_symbol(key) {
						keys << js_key_value(key)
					}
				}
				return js_new_array(keys)
			}
			keys, values := r.enumerable(o)?
			if name == 'values' {
				return js_new_array(values)
			}
			mut entries := []JsAny{cap: keys.len}
			for i, key in keys {
				entries << js_new_array([js_key_value(key), values[i]])
			}
			return js_new_array(entries)
		}
		'fromEntries' {
			if stv_is_nullish(a) {
				return none
			}
			to := js_new_object()
			for item in r.iterate(a)? {
				if !stv_is_object(item) {
					return none
				}
				key := r.get_at(item, 0)?
				value := r.get_at(item, 1)?
				r.create(to, r.to_key(key)?, value)?
			}
			return to
		}
		'groupBy' {
			return r.group_by(args, false)
		}
		else {
			return none
		}
	}
}

// assign is the part of Object.assign for one source.
fn (mut r JsRealm) assign(to JsAny, from JsAny) ? {
	for key in r.own_keys(from) {
		slot := r.own(js_ref(from), key) or { continue }
		if slot.flags & js_enumerable != 0 {
			r.put(to, key, r.slot_value(slot, from)?)?
		}
	}
}

// group_by is Object.groupBy and Map.groupBy.
fn (mut r JsRealm) group_by(args []JsAny, is_map bool) ?JsAny {
	items := js_arg(args, 0)
	callback := js_arg(args, 1)
	if stv_is_nullish(items) || callback.kind != .function_ {
		return none
	}
	mut group_names := []string{}
	mut keys := []JsAny{}
	mut groups := [][]JsAny{}
	for i, value in r.iterate(items)? {
		key := r.call(callback, JsAny{}, [value, js_any_number(i)])?
		mut at := -1
		if is_map {
			for k, known in keys {
				if stv_same_value_zero(known, key) {
					at = k
					break
				}
			}
			if at < 0 {
				keys << js_collection_key(key)
			}
		} else {
			name := r.to_key(key)?
			at = group_names.index(name)
			if at < 0 {
				group_names << name
			}
		}
		if at < 0 {
			groups << [value]
		} else {
			groups[at] << value
		}
	}
	if is_map {
		map_ := r.collection_construct(true, JsAny{})?
		for i, key in keys {
			mut o := js_loaded(map_)
			o.data.set_entry(key, js_new_array(groups[i]))
		}
		return map_
	}
	mut to := js_new_object()
	mut object := unsafe { to.object }
	object.proto = JsRef{}
	for i, name in group_names {
		r.create(to, name, js_new_array(groups[i]))?
	}
	return to
}

fn (mut r JsRealm) reflect_function(name string, args []JsAny) ?JsAny {
	a := js_arg(args, 0)
	b := js_arg(args, 1)
	if name == 'apply' {
		if a.kind != .function_ {
			return none
		}
		return r.call(a, b, r.list_of(js_arg(args, 2))?)
	}
	if name == 'construct' {
		new_target := if args.len > 2 { args[2] } else { a }
		if !js_is_constructor(a) || !js_is_constructor(new_target) {
			return none
		}
		return r.construct(a, r.list_of(b)?, new_target)
	}
	if !stv_is_object(a) {
		return none
	}
	match name {
		'defineProperty' {
			key := r.to_key(b)?
			return js_any_bool(r.define(a, key, r.to_descriptor(js_arg(args, 2))?)?)
		}
		'deleteProperty' {
			return js_any_bool(r.delete(a, r.to_key(b)?))
		}
		'get' {
			slot := r.find(js_ref(a), r.to_key(b)?) or { return JsAny{} }
			return r.slot_value(slot, if args.len > 2 { args[2] } else { a })
		}
		'set' {
			key := r.to_key(b)?
			return js_any_bool(r.set(a, key, js_arg(args, 2), if args.len > 3 { args[3] } else { a })?)
		}
		'has' {
			return js_any_bool(r.has(a, r.to_key(b)?))
		}
		'getOwnPropertyDescriptor' {
			return r.object_function(name, args)
		}
		'getPrototypeOf' {
			return r.proto(js_ref(a)).value()
		}
		'setPrototypeOf' {
			if !stv_is_object(b) && b.kind != .null_ {
				return none
			}
			return js_any_bool(r.set_proto(a, b))
		}
		'isExtensible' {
			return js_any_bool(r.is_extensible(js_ref(a)))
		}
		'preventExtensions' {
			r.object_function(name, args)?
			return js_any_bool(true)
		}
		'ownKeys' {
			return js_new_array(r.own_keys(a).map(js_key_value(it)))
		}
		else {
			return none
		}
	}
}

// locale_text is a number or a date for a locale. With arguments it is the call of another function,
// which only asks whether the text is empty.
fn (mut r JsRealm) locale_text(args []JsAny) ?JsAny {
	r.locale_list(js_arg(args, 0))?
	if args.len == 0 || js_arg(args, 1).kind == .null_ {
		return none
	}
	return js_any_text(' ')
}

fn (mut r JsRealm) object_method(name string, this JsAny, args []JsAny) ?JsAny {
	a := js_arg(args, 0)
	match name {
		'toString' {
			return js_any_string(r.object_text(this)?)
		}
		'toLocaleString' {
			return r.invoke(this, 'toString', [])
		}
		'valueOf' {
			return js_to_object(this)
		}
		'hasOwnProperty' {
			key := r.to_key(a)?
			o := js_to_object(this)?
			r.own(js_ref(o), key) or { return js_any_bool(false) }
			return js_any_bool(true)
		}
		'propertyIsEnumerable' {
			key := r.to_key(a)?
			o := js_to_object(this)?
			slot := r.own(js_ref(o), key) or { return js_any_bool(false) }
			return js_any_bool(slot.flags & js_enumerable != 0)
		}
		'isPrototypeOf' {
			if !stv_is_object(a) {
				return js_any_bool(false)
			}
			o := js_ref(js_to_object(this)?)
			mut p := r.proto(js_ref(a))
			for !p.is_null() {
				if js_same_ref(p, o) {
					return js_any_bool(true)
				}
				p = r.proto(p)
			}
			return js_any_bool(false)
		}
		'__defineGetter__', '__defineSetter__' {
			o := js_to_object(this)?
			f := js_arg(args, 1)
			if f.kind != .function_ {
				return none
			}
			key := r.to_key(a)?
			getter := name == '__defineGetter__'
			if !r.define(o, key, JsDescriptor{
				getter:     if getter { f } else { JsAny{} }
				setter:     if getter { JsAny{} } else { f }
				has_getter: getter
				has_setter: !getter
				flags:      js_enumerable | js_configurable
				present:    js_enumerable | js_configurable
			})? {
				return none
			}
			return JsAny{}
		}
		'__lookupGetter__', '__lookupSetter__' {
			o := js_to_object(this)?
			slot := r.find(js_ref(o), r.to_key(a)?) or { return JsAny{} }
			if slot.accessor == unsafe { nil } {
				return JsAny{}
			}
			return if name == '__lookupGetter__' {
				slot.accessor.getter
			} else {
				slot.accessor.setter
			}
		}
		else {
			return none
		}
	}
}

// object_text ports Object.prototype.toString.
fn (mut r JsRealm) object_text(this JsAny) ?[]u16 {
	if js_is_undefined(this) {
		return utf16_units('[object Undefined]')
	}
	if this.kind == .null_ {
		return utf16_units('[object Null]')
	}
	o := js_to_object(this)?
	mut tag := match o.kind {
		.array_ { 'Array' }
		.function_ { 'Function' }
		.date_ { 'Date' }
		.regexp_ { 'RegExp' }
		.wrapper_ {
			match js_primitive(o).kind {
				.string_ { 'String' }
				.number_ { 'Number' }
				.boolean_ { 'Boolean' }
				else { 'Object' }
			}
		}
		else { 'Object' }
	}
	mut out := utf16_units('[object ')
	own := r.get(o, js_key_to_string_tag)?
	if own.kind == .string_ {
		out << js_units(own)
	} else {
		out << utf16_units(tag)
	}
	out << u16(`]`)
	return out
}

fn (mut r JsRealm) function_method(name string, this JsAny, args []JsAny) ?JsAny {
	a := js_arg(args, 0)
	if name == '[Symbol.hasInstance]' {
		return js_any_bool(r.has_instance(this, a)?)
	}
	if this.kind != .function_ {
		return none
	}
	match name {
		'call' {
			return r.call(this, a, if args.len > 1 { args[1..] } else { []JsAny{} })
		}
		'apply' {
			list := js_arg(args, 1)
			return r.call(this, a, if stv_is_nullish(list) { []JsAny{} } else { r.list_of(list)? })
		}
		'bind' {
			mut length := f64(0)
			if own := r.own(js_ref(this), 'length') {
				n := r.slot_value(own, this)?
				if n.kind == .number_ {
					length = math.max(r.to_integer(n)? - math.max(args.len - 1, 0), 0)
				}
			}
			own_name := r.get(this, 'name')?
			target := if own_name.kind == .string_ { own_name } else { js_any_string([]) }
			mut o := js_function_object('bound')
			mut object := unsafe { o.object }
			object.proto = r.proto(js_ref(this))
			object.data = &JsData{
				source: this
				inner:  a
				args:   if args.len > 1 { args[1..].clone() } else { []JsAny{} }
			}
			o.object.add_slot('length', JsSlot{ value: js_any_number(length), flags: js_configurable })
			o.object.add_slot('name', JsSlot{
				value: js_concat(js_any_text('bound '), target)?
				flags: js_configurable
			})
			return o
		}
		'toString' {
			return js_any_text(js_function_text(this))
		}
		else {
			return none
		}
	}
}

// js_function_text ports Function.prototype.toString: what V8 writes for a builtin function, with the
// name it was made with.
fn js_function_text(f JsAny) string {
	line := js_ref(f).line()
	if line >= 0 {
		return 'function ${js_string_text(js_table().objects[line].slots[1].value)}() { [native code] }'
	}
	name := f.object.name
	if name == 'bound' {
		return 'function () { [native code] }'
	}
	if name == 'Function.prototype' {
		return 'function anonymous(\n) {\n\n}'
	}
	if name.starts_with('get ') || name.starts_with('set ') {
		last := if name.ends_with(']') {
			'[' + name.all_after_last('[')
		} else {
			name.all_after_last('.')
		}
		return 'function ${name[..3]} ${last}() { [native code] }'
	}
	return if name.starts_with('source ') {
		name[7..]
	} else {
		'function ${name}() { [native code] }'
	}
}

// has_instance ports OrdinaryHasInstance.
fn (mut r JsRealm) has_instance(f JsAny, v JsAny) ?bool {
	if f.kind != .function_ {
		return false
	}
	if js_function_name(f) == 'bound' {
		target := js_loaded(f).data.source
		method := r.method(target, js_key_has_instance)?
		return if method.kind == .function_ {
			stv_to_boolean(r.call(method, target, [v])?)
		} else {
			r.has_instance(target, v)?
		}
	}
	if !stv_is_object(v) {
		return false
	}
	wanted := r.get(f, 'prototype')?
	if !stv_is_object(wanted) {
		return none
	}
	mut p := r.proto(js_ref(v))
	for !p.is_null() {
		if js_same_ref(p, js_ref(wanted)) {
			return true
		}
		p = r.proto(p)
	}
	return false
}

// accessor_function is a getter or a setter of a builtin object.
fn (mut r JsRealm) accessor_function(name string, this JsAny, value JsAny) ?JsAny {
	if name.ends_with('[Symbol.species]') {
		return this
	}
	if name.starts_with('get RegExp.prototype.') {
		return r.regexp_getter(name.all_after_last('.'), this)
	}
	match name {
		'get Map.prototype.size', 'get Set.prototype.size' {
			if this.kind != (if name[4] == `M` { JsAnyKind.map_ } else { JsAnyKind.set_ }) {
				return none
			}
			return js_any_number(js_loaded(this).data.size)
		}
		'get Symbol.prototype.description' {
			symbol := js_this_primitive(this, .symbol_)?
			return js_any_string(js_symbol_description(symbol) or { return JsAny{} })
		}
		'get Object.prototype.__proto__' {
			return r.proto(js_ref(js_to_object(this)?)).value()
		}
		'set Object.prototype.__proto__' {
			if stv_is_nullish(this) {
				return none
			}
			if (stv_is_object(value) || value.kind == .null_) && stv_is_object(this)
				&& !r.set_proto(this, value) {
				return none
			}
			return JsAny{}
		}
		'get %IteratorPrototype%[Symbol.toStringTag]' {
			return js_any_text('Iterator')
		}
		'get %IteratorPrototype%.constructor' {
			return js_function_object('Iterator')
		}
		'set %IteratorPrototype%[Symbol.toStringTag]', 'set %IteratorPrototype%.constructor' {
			// SetterThatIgnoresPrototypeProperties.
			if !stv_is_object(this) || js_same_ref(js_ref(this), js_builtin_ref('%IteratorPrototype%')) {
				return none
			}
			key := if name.ends_with(']') { js_key_to_string_tag } else { 'constructor' }
			if _ := r.own(js_ref(this), key) {
				r.put(this, key, value)?
			} else {
				r.create(this, key, value)?
			}
			return JsAny{}
		}
		'get TypedArray.prototype[Symbol.toStringTag]' {
			return JsAny{}
		}
		else {
			if name.starts_with('get RegExp.') {
				// What RegExp keeps of the last search of the process (`RegExp.$1`): a text. No expression
				// has it, since eslint-utils does not read the property of a getter.
				return js_any_string([])
			}
			if name.starts_with('set RegExp.') {
				return JsAny{}
			}
			// The arguments and the caller of a function, which throw, and the buffers and the typed
			// arrays, which only take an object of theirs.
			return none
		}
	}
}

// js_this_primitive is thisNumberValue and the like: a primitive of that kind, or the one of its object.
fn js_this_primitive(this JsAny, kind JsAnyKind) ?JsAny {
	if this.kind == kind {
		return this
	}
	if this.kind == .wrapper_ {
		p := js_primitive(this)
		if p.kind == kind {
			return p
		}
	}
	return none
}

fn (mut r JsRealm) primitive_method(class string, name string, this JsAny, args []JsAny) ?JsAny {
	a := js_arg(args, 0)
	match class {
		'Boolean' {
			p := js_this_primitive(this, .boolean_)?
			return if name == 'valueOf' { p } else { r.to_string(p)? }
		}
		'Symbol' {
			p := js_this_primitive(this, .symbol_)?
			return if name == 'toString' { js_any_string(stv_symbol_string(p)) } else { p }
		}
		'BigInt' {
			p := js_this_primitive(this, .bigint_)?
			if name == 'valueOf' {
				return p
			}
			if name == 'toLocaleString' {
				return r.locale_text(args)
			}
			radix := if js_is_undefined(a) { 10.0 } else { r.to_integer(a)? }
			if radix < 2 || radix > 36 {
				return none
			}
			return js_any_text(if radix == 10 {
				js_bigint_text(p)
			} else {
				p.bigint.radix_str(u32(radix))
			})
		}
		else {}
	}
	x := js_this_primitive(this, .number_)?.number
	match name {
		'valueOf' {
			return js_any_number(x)
		}
		'toString' {
			radix := if js_is_undefined(a) { 10.0 } else { r.to_integer(a)? }
			return js_any_text(stv_number_to_string(x, radix)?)
		}
		'toFixed' {
			return js_any_text(stv_to_fixed(x, r.to_integer(a)?)?)
		}
		'toExponential' {
			digits := r.to_integer(a)?
			return js_any_text(stv_to_exponential(x, digits, js_is_undefined(a))?)
		}
		'toPrecision' {
			if js_is_undefined(a) {
				return js_any_text(js_number_to_string(x))
			}
			return js_any_text(stv_to_precision(x, r.to_integer(a)?)?)
		}
		else {
			return none
		}
	}
}

fn js_number_function(name string, a JsAny) ?JsAny {
	finite := a.kind == .number_ && !math.is_nan(a.number) && !math.is_inf(a.number, 0)
	match name {
		'isNaN' { return js_any_bool(a.kind == .number_ && math.is_nan(a.number)) }
		'isFinite' { return js_any_bool(finite) }
		'isInteger' { return js_any_bool(finite && a.number == math.trunc(a.number)) }
		'isSafeInteger' {
			return js_any_bool(finite && a.number == math.trunc(a.number)
				&& math.abs(a.number) <= 9007199254740991)
		}
		else { return none }
	}
}

// to_index ports ToIndex.
fn (mut r JsRealm) to_index(v JsAny) ?f64 {
	n := r.to_integer(v)?
	return if n < 0 || n > 9007199254740991 { none } else { n }
}

fn (mut r JsRealm) bigint_function(name string, args []JsAny) ?JsAny {
	n := r.to_index(js_arg(args, 0))?
	v := r.to_bigint(js_arg(args, 1))?
	x := *v.bigint
	if n == 0 {
		return js_any_bigint(big.zero_int)
	}
	if n > f64(js_max_bigint_bits) {
		// Past the bits of any BigInt: itself, or a RangeError for a negative one without a sign.
		return if name == 'asUintN' && x.signum < 0 { none } else { v }
	}
	size := u32(n)
	modulus := big.one_int.left_shift(size)
	mut low := stv_bigint_bitwise('&', x, modulus - big.one_int)
	if name == 'asIntN' && !(low < big.one_int.left_shift(size - 1)) {
		low = low - modulus
	}
	return js_any_bigint(low)
}

fn (mut r JsRealm) symbol_function(name string, args []JsAny) ?JsAny {
	a := js_arg(args, 0)
	if name == 'for' {
		// The symbol of the registry with that key: the same one for the same key.
		return js_any_symbol([js_registered_prefix].bytestr() + stv_key_string(r.to_units(a)?))
	}
	// keyFor: a TypeError for what is not a symbol; undefined for one that is not registered.
	if a.kind != .symbol_ {
		return none
	}
	return if js_symbol_is_registered(a) {
		js_any_string(js_symbol_description(a) or { []u16{} })
	} else {
		JsAny{}
	}
}

// promise_function is a static method of Promise: it gives a Promise when it is called on Promise
// itself, and throws on any other value (no other constructor calls what it is given).
fn (mut r JsRealm) promise_function(this JsAny) ?JsAny {
	return if js_function_name(this) == 'Promise' {
		js_new_opaque('Promise.prototype')
	} else {
		none
	}
}

fn (mut r JsRealm) promise_method(name string, this JsAny, args []JsAny) ?JsAny {
	if name == 'then' {
		return if this.kind == .opaque_ { js_new_opaque('Promise.prototype') } else { none }
	}
	if name == 'catch' {
		return r.invoke(this, 'then', [JsAny{}, js_arg(args, 0)])
	}
	if !stv_is_object(this) {
		return none
	}
	return r.invoke(this, 'then', [js_arg(args, 0), js_arg(args, 0)])
}

// typed_function: `of` of a typed array, whose elements are numbers (or BigInts), and the ones of
// Uint8Array that read a text; `from` takes as its second argument a function, which no builtin gives.
fn (mut r JsRealm) typed_function(name string, this JsAny, args []JsAny) ?JsAny {
	a := js_arg(args, 0)
	if name == 'fromHex' {
		if a.kind != .string_ || js_string_length(a) % 2 != 0 || js_units(a).any(stv_hex_value(it) < 0) {
			return none
		}
		return js_new_opaque('Uint8Array.prototype')
	}
	class := js_function_name(this)
	if name != 'of' || !class.ends_with('Array') || class in ['Array', 'TypedArray'] {
		return none
	}
	for arg in args {
		if class.starts_with('Big') {
			r.to_bigint(arg)?
		} else {
			r.to_number(arg)?
		}
	}
	return js_new_opaque('${class}.prototype')
}

fn (mut r JsRealm) math_function(name string, args []JsAny) ?JsAny {
	match name {
		'max', 'min', 'hypot' {
			// ToNumber of every argument, in order, before anything else.
			mut numbers := []f64{cap: args.len}
			for a in args {
				numbers << r.to_number(a)?
			}
			return js_any_number(if name == 'hypot' {
				js_math_hypot(numbers)
			} else {
				stv_math_extreme(name == 'max', numbers)
			})
		}
		'atan2', 'pow', 'imul' {
			x := r.to_number(js_arg(args, 0))?
			y := r.to_number(js_arg(args, 1))?
			return js_any_number(match name {
				'atan2' { js_math_atan2(x, y) }
				'pow' { stv_power(x, y) }
				else { f64(i32(u32(stv_to_int32(x)) * u32(stv_to_int32(y)))) }
			})
		}
		'random' {
			// A number V8 draws: between 0 and 1.
			return js_any_number(0.5)
		}
		else {}
	}
	x := r.to_number(js_arg(args, 0))?
	match name {
		'abs', 'ceil', 'floor', 'round', 'sign', 'trunc' {
			return js_any_number(stv_math_unary('Math.${name}', x))
		}
		'sqrt' {
			// IEEE 754 square root is correctly rounded, in V8 as in C.
			return js_any_number(math.sqrt(x))
		}
		'fround' {
			return js_any_number(f64(f32(x)))
		}
		'f16round' {
			return js_any_number(stv_f16round(x))
		}
		'clz32' {
			mut n := 32
			for v := stv_to_uint32(x); v != 0; v >>= 1 {
				n--
			}
			return js_any_number(n)
		}
		else {
			// V8's fdlibm, to the last bit (js_math.v).
			return js_any_number(js_math_function('Math.${name}', x)?)
		}
	}
}
