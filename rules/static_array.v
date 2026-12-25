module rules

import math

// The functions of Array and Array.prototype for static_value.v, on any array-like object, as the
// specification writes them (V8's own ways give the same), and the iterators: the ones of arrays,
// strings, Maps, Sets and of RegExp.prototype[Symbol.matchAll], the functions of
// Iterator.prototype and the iteration of a value (`[...v]`).

// js_max_elements bounds the elements of an array and js_max_work the steps of the loops of an
// evaluation: ESLint has the memory of the process and all the time there is, so past them it runs
// out of memory or takes minutes for one expression.
const js_max_elements = 1 << 24
const js_max_work = i64(1) << 28

const js_max_integer = f64(9007199254740991)

// step counts the steps of a loop; none once they are too many.
fn (mut r JsRealm) step(n int) ? {
	r.work += n
	if r.work > js_max_work {
		return none
	}
}

// js_integer_key is the integer a property key names, up to 2^53 - 1, or -1.
fn js_integer_key(key string) f64 {
	if key.len == 0 || key.len > 16 || key[0] < `0` || key[0] > `9` || (key[0] == `0` && key.len > 1) {
		return -1
	}
	mut n := i64(0)
	for c in key {
		if c < `0` || c > `9` {
			return -1
		}
		n = n * 10 + i64(c - `0`)
	}
	return if n <= 9007199254740991 { f64(n) } else { -1 }
}

// next_index is the first index of an array-like object from `k` on (before `end`) where it has an
// element, or `end`.
fn (mut r JsRealm) next_index(v JsAny, k f64, end f64) f64 {
	mut i := k
	for i < end && i < k + 64 {
		if r.has_at(v, i) {
			return i
		}
		i++
	}
	return if i < end { r.near_index(v, i, end, true) } else { end }
}

// previous_index is the last one at or before `k`, or -1.
fn (mut r JsRealm) previous_index(v JsAny, k f64) f64 {
	mut i := k
	for i >= 0 && i > k - 64 {
		if r.has_at(v, i) {
			return i
		}
		i--
	}
	return if i >= 0 { r.near_index(v, i, -1, false) } else { -1 }
}

// near_index is the element of the object and its prototypes closest to an index on one side of it,
// or `end`: a hole of any length takes as long as the properties there are.
fn (mut r JsRealm) near_index(v JsAny, from f64, end f64, after bool) f64 {
	mut best := end
	mut ref := js_ref(v)
	for !ref.is_null() {
		for key in r.own_keys(ref.value()) {
			i := js_integer_key(key)
			if i < 0 {
				continue
			}
			if after && i >= from && i < best {
				best = i
			} else if !after && i <= from && i > best {
				best = i
			}
		}
		ref = r.proto(ref)
	}
	return best
}

// create_at is CreateDataPropertyOrThrow of an index.
fn (mut r JsRealm) create_at(v JsAny, i f64, value JsAny) ? {
	if v.kind == .array_ && v.object != unsafe { nil } {
		mut o := js_loaded(v)
		if !o.fixed && !o.sparse && i == o.elements.len && (i < o.length || !o.length_fixed) {
			if o.elements.len >= js_max_elements {
				return none
			}
			o.elements << value
			if o.length < u32(o.elements.len) {
				o.length = u32(o.elements.len)
			}
			return
		}
	}
	r.create(v, js_index_key(i), value)?
}

// put_at is `v[i] = value` in strict code.
fn (mut r JsRealm) put_at(v JsAny, i f64, value JsAny) ? {
	if v.kind == .array_ && v.object != unsafe { nil } {
		mut o := js_loaded(v)
		if i < o.elements.len && o.elements[int(i)].kind != .hole_ {
			o.elements[int(i)] = value
			return
		}
	}
	r.put(v, js_index_key(i), value)?
}

fn (mut r JsRealm) put_length(v JsAny, length f64) ? {
	r.put(v, 'length', js_any_number(length))?
}

// js_array_of_length is ArrayCreate: none for the RangeError of a length past 2^32 - 1.
fn js_array_of_length(length f64) ?JsAny {
	if length > 4294967295 {
		return none
	}
	v := js_new_array([])
	mut o := js_loaded(v)
	o.length = u32(length)
	return v
}

// new_array_of_length is Array(…).
fn (mut r JsRealm) new_array_of_length(args []JsAny) ?JsAny {
	if args.len != 1 || args[0].kind != .number_ {
		return js_new_array(args.clone())
	}
	length := args[0].number
	if length != f64(stv_to_uint32(length)) {
		return none
	}
	return js_array_of_length(length)
}

// array_species_create ports ArraySpeciesCreate.
fn (mut r JsRealm) array_species_create(o JsAny, length f64) ?JsAny {
	if o.kind != .array_ {
		return js_array_of_length(length)
	}
	mut c := r.get(o, 'constructor')?
	if stv_is_object(c) {
		c = r.get(c, js_key_species)?
		if c.kind == .null_ {
			c = JsAny{}
		}
	}
	if js_is_undefined(c) || js_function_name(c) == 'Array' {
		return js_array_of_length(length)
	}
	return r.construct(c, [js_any_number(length)], c)
}

// relative_index is the start or the end that slice, fill and the like are given: a negative one
// counts from the end.
fn (mut r JsRealm) relative_index(v JsAny, length f64, missing f64) ?f64 {
	if js_is_undefined(v) {
		return missing
	}
	n := r.to_integer(v)?
	return if n < 0 { math.max(length + n, 0) } else { math.min(n, length) }
}

fn (mut r JsRealm) array_function(name string, this JsAny, args []JsAny) ?JsAny {
	match name {
		'isArray' {
			return js_any_bool(js_arg(args, 0).kind == .array_)
		}
		'of' {
			a := if js_is_constructor(this) {
				r.construct(this, [js_any_number(args.len)], this)?
			} else {
				js_array_of_length(args.len)?
			}
			for i, value in args {
				r.create_at(a, i, value)?
			}
			r.put_length(a, args.len)?
			return a
		}
		'from' {
			return r.array_from(this, args)
		}
		'fromAsync' {
			return js_new_opaque('Promise.prototype')
		}
		else {
			return none
		}
	}
}

fn (mut r JsRealm) array_from(this JsAny, args []JsAny) ?JsAny {
	items := js_arg(args, 0)
	mapper := js_arg(args, 1)
	if !js_is_undefined(mapper) && mapper.kind != .function_ {
		return none
	}
	method := r.method(items, js_key_iterator)?
	mut values := []JsAny{}
	mut a := JsAny{}
	if method.kind == .function_ {
		a = if js_is_constructor(this) { r.construct(this, [], this)? } else { js_new_array([]) }
		values = r.iterate_with(items, method)?
	} else {
		from := js_to_object(items)?
		length := r.length_of(from)?
		a = if js_is_constructor(this) {
			r.construct(this, [js_any_number(length)], this)?
		} else {
			js_array_of_length(length)?
		}
		if length > js_max_elements {
			return none
		}
		for i in 0 .. int(length) {
			values << r.get_at(from, i)?
		}
	}
	for i, value in values {
		r.create_at(a, i, if mapper.kind == .function_ {
			r.call(mapper, js_arg(args, 2), [value, js_any_number(i)])?
		} else {
			value
		})?
	}
	r.put_length(a, values.len)?
	return a
}

fn (mut r JsRealm) array_method(name string, this JsAny, args []JsAny) ?JsAny {
	a := js_arg(args, 0)
	b := js_arg(args, 1)
	o := js_to_object(this)?
	match name {
		'keys', 'values', 'entries' {
			return js_new_iterator('Array', name, o)
		}
		'toString' {
			join := r.get(o, 'join')?
			return if join.kind == .function_ {
				r.call(join, o, [])?
			} else {
				js_any_string(r.object_text(o)?)
			}
		}
		'concat' {
			return r.array_concat(o, args)
		}
		'join' {
			return r.array_join(o, a, none)
		}
		'toLocaleString' {
			return r.array_join(o, JsAny{}, args[..math.min(args.len, 2)])
		}
		else {}
	}
	length := r.length_of(o)?
	match name {
		'at' {
			n := r.to_integer(a)?
			k := if n < 0 { length + n } else { n }
			return if k < 0 || k >= length { JsAny{} } else { r.get_at(o, k)? }
		}
		'includes', 'indexOf' {
			if length == 0 {
				return if name == 'includes' { js_any_bool(false) } else { js_any_number(-1) }
			}
			mut k := r.relative_index(b, length, 0)?
			if name == 'includes' && js_is_undefined(a) {
				// A hole is undefined too.
				for k < length {
					r.step(1)?
					if js_is_undefined(r.get_at(o, k)?) {
						return js_any_bool(true)
					}
					k++
				}
				return js_any_bool(false)
			}
			for {
				k = r.next_index(o, k, length)
				if k >= length {
					break
				}
				r.step(1)?
				value := r.get_at(o, k)?
				if name == 'includes' {
					if stv_same_value_zero(value, a) {
						return js_any_bool(true)
					}
				} else if stv_strict_equal(value, a) {
					return js_any_number(k)
				}
				k++
			}
			return if name == 'includes' { js_any_bool(false) } else { js_any_number(-1) }
		}
		'lastIndexOf' {
			if length == 0 {
				return js_any_number(-1)
			}
			n := if args.len > 1 { r.to_integer(b)? } else { length - 1 }
			mut k := if n >= 0 { math.min(n, length - 1) } else { length + n }
			for k >= 0 {
				k = r.previous_index(o, k)
				if k < 0 {
					break
				}
				r.step(1)?
				if stv_strict_equal(r.get_at(o, k)?, a) {
					return js_any_number(k)
				}
				k--
			}
			return js_any_number(-1)
		}
		'slice' {
			from := r.relative_index(a, length, 0)?
			to := r.relative_index(b, length, length)?
			count := math.max(to - from, 0)
			out := r.array_species_create(o, count)?
			r.copy_elements(o, from, to, out, 0)?
			r.put_length(out, count)?
			return out
		}
		'flat' {
			depth := if js_is_undefined(a) { 1.0 } else { r.to_integer(a)? }
			out := r.array_species_create(o, 0)?
			r.flatten(out, o, length, depth)?
			return out
		}
		'every', 'some', 'forEach', 'filter', 'map', 'flatMap', 'find', 'findIndex', 'findLast',
		'findLastIndex', 'reduce', 'reduceRight' {
			return r.array_callback(name, o, length, args)
		}
		'push' {
			if length + args.len > js_max_integer {
				return none
			}
			for i, value in args {
				r.put_at(o, length + i, value)?
			}
			r.put_length(o, length + args.len)?
			return js_any_number(length + args.len)
		}
		'pop' {
			if length == 0 {
				r.put_length(o, 0)?
				return JsAny{}
			}
			value := r.get_at(o, length - 1)?
			r.remove(o, js_index_key(length - 1))?
			r.put_length(o, length - 1)?
			return value
		}
		'shift' {
			if length == 0 {
				r.put_length(o, 0)?
				return JsAny{}
			}
			value := r.get_at(o, 0)?
			r.move_elements(o, 1, 0, length - 1)?
			r.remove(o, js_index_key(length - 1))?
			r.put_length(o, length - 1)?
			return value
		}
		'unshift' {
			if args.len > 0 {
				if length + args.len > js_max_integer {
					return none
				}
				r.move_elements(o, 0, args.len, length)?
				for i, value in args {
					r.put_at(o, i, value)?
				}
			}
			r.put_length(o, length + args.len)?
			return js_any_number(length + args.len)
		}
		'copyWithin' {
			to := r.relative_index(a, length, 0)?
			from := r.relative_index(b, length, 0)?
			end := r.relative_index(js_arg(args, 2), length, length)?
			r.move_elements(o, from, to, math.min(end - from, length - to))?
			return o
		}
		'fill' {
			from := r.relative_index(b, length, 0)?
			to := r.relative_index(js_arg(args, 2), length, length)?
			for k := from; k < to; k++ {
				r.step(1)?
				r.put_at(o, k, a)?
			}
			return o
		}
		'reverse' {
			for low := f64(0); low < math.floor(length / 2); low++ {
				r.step(1)?
				high := length - 1 - low
				has_low := r.has_at(o, low)
				first := if has_low { r.get_at(o, low)? } else { JsAny{} }
				has_high := r.has_at(o, high)
				last := if has_high { r.get_at(o, high)? } else { JsAny{} }
				if has_high {
					r.put_at(o, low, last)?
				} else if has_low {
					r.remove(o, js_index_key(low))?
				}
				if has_low {
					r.put_at(o, high, first)?
				} else if has_high {
					r.remove(o, js_index_key(high))?
				}
			}
			return o
		}
		'sort' {
			if !js_is_undefined(a) && a.kind != .function_ {
				return none
			}
			mut values := []JsAny{}
			for k := r.next_index(o, 0, length); k < length; k = r.next_index(o, k + 1, length) {
				r.step(1)?
				values << r.get_at(o, k)?
			}
			for i, value in r.sorted(values, a)? {
				r.put_at(o, i, value)?
			}
			for k := r.next_index(o, values.len, length); k < length; k = r.next_index(o, k + 1, length) {
				r.remove(o, js_index_key(k))?
			}
			return o
		}
		'splice' {
			from := r.relative_index(a, length, 0)?
			count := if args.len == 0 {
				0.0
			} else if args.len == 1 {
				length - from
			} else {
				math.min(math.max(r.to_integer(b)?, 0), length - from)
			}
			items := if args.len > 2 { args[2..] } else { []JsAny{} }
			if length + items.len - count > js_max_integer {
				return none
			}
			out := r.array_species_create(o, count)?
			r.copy_elements(o, from, from + count, out, 0)?
			r.put_length(out, count)?
			if f64(items.len) != count {
				r.move_elements(o, from + count, from + items.len, length - count - from)?
				for k := length - 1; k >= length - count + items.len; k-- {
					r.step(1)?
					r.remove(o, js_index_key(k))?
				}
			}
			for i, value in items {
				r.put_at(o, from + i, value)?
			}
			r.put_length(o, length - count + items.len)?
			return out
		}
		else {}
	}
	// The ones that give a new array with all the elements.
	mut values := []JsAny{}
	if name == 'toSorted' && !js_is_undefined(a) && a.kind != .function_ {
		return none
	}
	if length > js_max_elements {
		return none
	}
	for i in 0 .. int(length) {
		values << r.get_at(o, i)?
	}
	match name {
		'toReversed' {
			return js_new_array(values.reverse())
		}
		'toSorted' {
			return js_new_array(r.sorted(values, a)?)
		}
		'with' {
			n := r.to_integer(a)?
			k := if n < 0 { length + n } else { n }
			if k < 0 || k >= length {
				return none
			}
			values[int(k)] = b
			return js_new_array(values)
		}
		'toSpliced' {
			from := int(r.relative_index(a, length, 0)?)
			count := if args.len == 0 {
				0
			} else if args.len == 1 {
				int(length) - from
			} else {
				int(math.min(math.max(r.to_integer(b)?, 0), length - from))
			}
			mut out := values[..from].clone()
			if args.len > 2 {
				out << args[2..]
			}
			out << values[from + count..]
			return js_new_array(out)
		}
		else {
			return none
		}
	}
}

// copy_elements creates in `to`, from an index on, the elements from..end of an array-like object,
// with its holes.
fn (mut r JsRealm) copy_elements(v JsAny, from f64, end f64, to JsAny, at f64) ? {
	for k := r.next_index(v, from, end); k < end; k = r.next_index(v, k + 1, end) {
		r.step(1)?
		r.create_at(to, at + k - from, r.get_at(v, k)?)?
	}
}

// move_elements writes `count` elements of an object at another index of it, with their holes, from
// the end that is not written over.
fn (mut r JsRealm) move_elements(v JsAny, from f64, to f64, count f64) ? {
	backward := from < to
	for i := f64(0); i < count; i++ {
		r.step(1)?
		k := if backward { count - 1 - i } else { i }
		if r.has_at(v, from + k) {
			r.put_at(v, to + k, r.get_at(v, from + k)?)?
		} else {
			r.remove(v, js_index_key(to + k))?
		}
	}
}

// sorted ports SortIndexedProperties: undefined last, and the order of the strings of the others
// unless there is a comparison function. (No expression can see the order that one gives: sort and
// toSorted are only called by another function, with a builtin function as the comparison.)
fn (mut r JsRealm) sorted(values []JsAny, compare JsAny) ?[]JsAny {
	mut defined := values.filter(!js_is_undefined(it))
	mut keys := []JsAny{}
	if compare.kind != .function_ {
		for value in defined {
			keys << r.to_string(value)?
		}
	}
	mut order := []int{len: defined.len, init: index}
	mut other := []int{len: defined.len}
	for width := 1; width < order.len; width *= 2 {
		for start := 0; start < order.len; start += 2 * width {
			middle := math.min(start + width, order.len)
			end := math.min(start + 2 * width, order.len)
			mut i := start
			mut j := middle
			for at in start .. end {
				mut left := i < middle
				if left && j < end {
					if compare.kind == .function_ {
						r.step(1)?
						n := r.to_number(r.call(compare, JsAny{}, [defined[order[i]],
							defined[order[j]]])?)?
						left = !(n > 0)
					} else {
						left = js_string_compare(keys[order[i]], keys[order[j]]) <= 0
					}
				}
				if left {
					other[at] = order[i]
					i++
				} else {
					other[at] = order[j]
					j++
				}
			}
		}
		order, other = unsafe { other }, unsafe { order }
	}
	mut out := []JsAny{cap: values.len}
	for i in order {
		out << defined[i]
	}
	for out.len < values.len {
		out << JsAny{}
	}
	return out
}

// array_concat ports Array.prototype.concat.
fn (mut r JsRealm) array_concat(o JsAny, args []JsAny) ?JsAny {
	out := r.array_species_create(o, 0)?
	mut n := f64(0)
	for i in 0 .. args.len + 1 {
		item := if i == 0 { o } else { args[i - 1] }
		mut spread := false
		if stv_is_object(item) {
			wanted := r.get(item, js_key_spreadable)?
			spread = if js_is_undefined(wanted) {
				item.kind == .array_
			} else {
				stv_to_boolean(wanted)
			}
		}
		if !spread {
			if n >= js_max_integer {
				return none
			}
			r.create_at(out, n, item)?
			n++
			continue
		}
		length := r.length_of(item)?
		if n + length > js_max_integer {
			return none
		}
		r.copy_elements(item, 0, length, out, n)?
		n += length
	}
	r.put_length(out, n)?
	return out
}

struct JsFlatten {
	source JsAny
	length f64
	depth  f64
mut:
	at f64
}

// flatten ports FlattenIntoArray.
fn (mut r JsRealm) flatten(out JsAny, o JsAny, length f64, depth f64) ? {
	mut n := f64(0)
	mut levels := [JsFlatten{
		source: o
		length: length
		depth:  depth
	}]
	for levels.len > 0 {
		mut level := unsafe { &levels[levels.len - 1] }
		k := r.next_index(level.source, level.at, level.length)
		if k >= level.length {
			levels.pop()
			continue
		}
		r.step(1)?
		level.at = k + 1
		value := r.get_at(level.source, k)?
		if level.depth > 0 && value.kind == .array_ {
			if levels.len > js_max_calls {
				// An array inside itself: V8's stack overflows.
				return none
			}
			levels << JsFlatten{
				source: value
				length: r.length_of(value)?
				depth:  level.depth - 1
			}
			continue
		}
		r.create_at(out, n, value)?
		n++
	}
}

// array_join ports CycleProtectedArrayJoin of V8 (join and toLocaleString): '' for an array whose
// join is in progress. `locale` are the arguments of toLocaleString.
fn (mut r JsRealm) array_join(o JsAny, separator JsAny, locale ?[]JsAny) ?JsAny {
	length := r.length_of(o)?
	glue := if js_is_undefined(separator) { js_any_text(',') } else { r.to_string(separator)? }
	if length == 0 {
		return js_any_string([])
	}
	size := js_string_length(glue)
	if size > 0 && (length - 1) * size > js_max_string {
		return none
	}
	for other in r.joining {
		if js_same_ref(other, js_ref(o)) {
			return js_any_string([])
		}
	}
	r.joining << js_ref(o)
	text := r.join_elements(o, length, glue, locale)
	r.joining.pop()
	return text
}

fn (mut r JsRealm) join_elements(o JsAny, length f64, glue JsAny, locale ?[]JsAny) ?JsAny {
	mut out := JsTextBuilder{}
	mut written := f64(0) // the separators
	mut k := f64(0)
	for {
		k = r.next_index(o, k, length)
		last := math.min(k, length - 1)
		if js_string_length(glue) > 0 && last > written {
			out.add(js_repeat(glue, int(last - written))?)?
		}
		written = last
		if k >= length {
			break
		}
		r.step(1)?
		value := r.get_at(o, k)?
		if !stv_is_nullish(value) {
			text := if args := locale { r.invoke(value, 'toLocaleString', args)? } else { value }
			out.add(r.to_string(text)?)?
		}
		k++
	}
	return out.finish()
}

// array_callback is a method that calls a function with each element.
fn (mut r JsRealm) array_callback(name string, o JsAny, length f64, args []JsAny) ?JsAny {
	f := js_arg(args, 0)
	this := js_arg(args, 1)
	if f.kind != .function_ {
		return none
	}
	match name {
		'find', 'findIndex', 'findLast', 'findLastIndex' {
			// A hole is an element too: undefined.
			last := name.starts_with('findLast')
			for i := f64(0); i < length; i++ {
				r.step(1)?
				k := if last { length - 1 - i } else { i }
				value := r.get_at(o, k)?
				if stv_to_boolean(r.call(f, this, [value, js_any_number(k), o])?) {
					return if name.ends_with('Index') { js_any_number(k) } else { value }
				}
			}
			return if name.ends_with('Index') { js_any_number(-1) } else { JsAny{} }
		}
		'reduce' {
			mut k := f64(0)
			mut result := this
			if args.len < 2 {
				k = r.next_index(o, 0, length)
				if k >= length {
					return none
				}
				result = r.get_at(o, k)?
				k++
			}
			for k = r.next_index(o, k, length); k < length; k = r.next_index(o, k + 1, length) {
				r.step(1)?
				result = r.call(f, JsAny{}, [result, r.get_at(o, k)?, js_any_number(k), o])?
			}
			return result
		}
		'reduceRight' {
			mut k := length - 1
			mut result := this
			if args.len < 2 {
				k = r.previous_index(o, k)
				if k < 0 {
					return none
				}
				result = r.get_at(o, k)?
				k--
			}
			for k = r.previous_index(o, k); k >= 0; k = r.previous_index(o, k - 1) {
				r.step(1)?
				result = r.call(f, JsAny{}, [result, r.get_at(o, k)?, js_any_number(k), o])?
			}
			return result
		}
		else {}
	}
	out := match name {
		'filter', 'flatMap' { r.array_species_create(o, 0)? }
		'map' { r.array_species_create(o, length)? }
		else { JsAny{} }
	}
	mut n := f64(0)
	for k := r.next_index(o, 0, length); k < length; k = r.next_index(o, k + 1, length) {
		r.step(1)?
		value := r.get_at(o, k)?
		result := r.call(f, this, [value, js_any_number(k), o])?
		match name {
			'every' {
				if !stv_to_boolean(result) {
					return js_any_bool(false)
				}
			}
			'some' {
				if stv_to_boolean(result) {
					return js_any_bool(true)
				}
			}
			'filter' {
				if stv_to_boolean(result) {
					r.create_at(out, n, value)?
					n++
				}
			}
			'map' {
				r.create_at(out, k, result)?
			}
			'flatMap' {
				if result.kind == .array_ {
					size := r.length_of(result)?
					for i := r.next_index(result, 0, size); i < size; i = r.next_index(result, i + 1, size) {
						r.step(1)?
						r.create_at(out, n, r.get_at(result, i)?)?
						n++
					}
				} else {
					r.create_at(out, n, result)?
					n++
				}
			}
			else {}
		}
	}
	return match name {
		'every' { js_any_bool(true) }
		'some' { js_any_bool(false) }
		else { out }
	}
}

// Iterators.

// js_new_iterator is an iterator: `class` is `Array`, `Map`, `Set`, `String` or `RegExp String`, and
// `mode` whether it gives the keys, the values or both (the first three).
fn js_new_iterator(class string, mode string, source JsAny) JsAny {
	proto := if class in ['Array', 'Map', 'Set'] {
		js_builtin_ref('%${class}IteratorPrototype%')
	} else {
		// No expression reaches these prototypes.
		js_ref(js_object_of(&JsObject{
			kind:  .object_
			proto: js_builtin_ref('%IteratorPrototype%')
			keys:  ['next', js_key_to_string_tag]
			slots: [
				JsSlot{
					value: js_function_object('%${class}IteratorPrototype%.next')
					flags: js_method
				},
				JsSlot{
					value: js_any_text('${class} Iterator')
					flags: js_configurable
				},
			]
		}))
	}
	return js_object_of(&JsObject{
		kind:  .iterator_
		name:  class
		proto: proto
		data:  &JsData{
			mode:   mode
			source: source
		}
	})
}

// JsStep is what an iterator gives next.
struct JsStep {
	value JsAny
	done  bool
}

// advance is the `next` of an iterator of js_new_iterator.
fn (mut r JsRealm) advance(v JsAny) ?JsStep {
	mut d := js_loaded(v).data
	if d.done {
		return JsStep{
			done: true
		}
	}
	at := d.at
	match v.object.name {
		'Array' {
			if at < r.length_of(d.source)? {
				d.at++
				return JsStep{
					value: match d.mode {
						'keys' { js_any_number(at) }
						'values' { r.get_at(d.source, at)? }
						else { js_new_array([js_any_number(at), r.get_at(d.source, at)?]) }
					}
				}
			}
		}
		'String' {
			if at < js_string_length(d.source) {
				i := int(at)
				first := js_string_at(d.source, i)
				pair := first >= 0xd800 && first <= 0xdbff && i + 1 < js_string_length(d.source)
				second := if pair { js_string_at(d.source, i + 1) } else { u16(0) }
				if pair && second >= 0xdc00 && second <= 0xdfff {
					d.at += 2
					return JsStep{
						value: js_any_string([first, second])
					}
				}
				d.at++
				return JsStep{
					value: js_any_string([first])
				}
			}
		}
		'Map', 'Set' {
			mut from := js_loaded(d.source).data
			mut i := int(at)
			for i < from.entry_keys.len && from.deleted[i] {
				i++
			}
			if i < from.entry_keys.len {
				d.at = i + 1
				key := from.entry_keys[i]
				value := if v.object.name == 'Map' { from.entry_values[i] } else { key }
				return JsStep{
					value: match d.mode {
						'keys' { key }
						'values' { value }
						else { js_new_array([key, value]) }
					}
				}
			}
		}
		else {
			// A `g` iterator goes on until there is no match, another one gives one.
			match_ := r.regexp_exec(d.source, d.inner)?
			if match_.kind != .null_ {
				if d.mode == '' {
					d.done = true
				} else if js_string_length(r.to_string(r.get(match_, '0')?)?) == 0 {
					index := r.to_length(r.get(d.source, 'lastIndex')?)?
					r.put(d.source, 'lastIndex', js_any_number(js_advance_index(js_units(d.inner),
						index, d.mode == 'u')))?
				}
				return JsStep{
					value: match_
				}
			}
		}
	}
	d.done = true
	d.source = JsAny{}
	return JsStep{
		done: true
	}
}

// iterate gives the values of an iterable; none for what is not one and for what its iterator
// throws.
fn (mut r JsRealm) iterate(v JsAny) ?[]JsAny {
	method := r.get(v, js_key_iterator)?
	return r.iterate_with(v, method)
}

fn (mut r JsRealm) iterate_with(v JsAny, method JsAny) ?[]JsAny {
	iterator := r.call(method, v, [])?
	if !stv_is_object(iterator) {
		return none
	}
	next := r.get(iterator, 'next')?
	mut out := []JsAny{}
	for {
		step := r.next_step(iterator, next)?
		if step.done {
			return out
		}
		if out.len >= js_max_elements {
			return none
		}
		out << step.value
	}
	return none
}

// next_step is IteratorStepValue.
fn (mut r JsRealm) next_step(iterator JsAny, next JsAny) ?JsStep {
	if iterator.kind == .iterator_ && next.kind == .function_
		&& js_function_name(next) == '%${iterator.object.name}IteratorPrototype%.next' {
		return r.advance(iterator)
	}
	r.step(1)?
	result := r.call(next, iterator, [])?
	if !stv_is_object(result) {
		return none
	}
	if stv_to_boolean(r.get(result, 'done')?) {
		return JsStep{
			done: true
		}
	}
	return JsStep{
		value: r.get(result, 'value')?
	}
}

// close_iterator ports IteratorClose after a normal completion.
fn (mut r JsRealm) close_iterator(iterator JsAny) ? {
	f := r.method(iterator, 'return')?
	if f.kind == .function_ && !stv_is_object(r.call(f, iterator, [])?) {
		return none
	}
}

// iterator_function is the `next` of an iterator or a function of Iterator.prototype.
fn (mut r JsRealm) iterator_function(name string, this JsAny, args []JsAny) ?JsAny {
	if name.ends_with('IteratorPrototype%.next') {
		if this.kind != .iterator_ || js_loaded(this).name != name[1..].all_before('IteratorPrototype%') {
			return none
		}
		step := r.advance(this)?
		return js_new_result(step.value, step.done)
	}
	if name.ends_with('[Symbol.iterator]') {
		return this
	}
	if !stv_is_object(this) {
		return none
	}
	if name.ends_with('[Symbol.dispose]') {
		f := r.method(this, 'return')?
		if f.kind == .function_ {
			r.call(f, this, [])?
		}
		return JsAny{}
	}
	method := name.all_after_last('.')
	a := js_arg(args, 0)
	if method in ['take', 'drop'] {
		n := r.to_number(a)?
		if math.is_nan(n) || r.to_integer(a)? < 0 {
			return none
		}
	} else if method != 'toArray' && a.kind != .function_ {
		return none
	}
	next := r.get(this, 'next')?
	if method in ['map', 'filter', 'take', 'drop', 'flatMap'] {
		// An iterator helper: no expression can iterate one, since what a callback returns is only
		// asked whether it is true, and a function that makes an iterator takes no argument.
		return js_new_opaque('%IteratorPrototype%')
	}
	mut values := []JsAny{}
	mut result := js_arg(args, 1)
	mut i := 0
	if method == 'reduce' && args.len < 2 {
		first := r.next_step(this, next)?
		if first.done {
			return none
		}
		result = first.value
		i = 1
	}
	for {
		step := r.next_step(this, next)?
		if step.done {
			break
		}
		r.step(1)?
		if method == 'toArray' {
			values << step.value
			if values.len > js_max_elements {
				return none
			}
			continue
		}
		if method == 'reduce' {
			result = r.call(a, JsAny{}, [result, step.value, js_any_number(i)])?
			i++
			continue
		}
		found := stv_to_boolean(r.call(a, JsAny{}, [step.value, js_any_number(i)])?)
		i++
		if (method in ['some', 'find'] && found) || (method == 'every' && !found) {
			r.close_iterator(this)?
			return if method == 'find' { step.value } else { js_any_bool(found) }
		}
	}
	return match method {
		'toArray' { js_new_array(values) }
		'reduce' { result }
		'some' { js_any_bool(false) }
		'every' { js_any_bool(true) }
		else { JsAny{} }
	}
}
