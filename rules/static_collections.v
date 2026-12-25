module rules

import math

// Map and Set for static_value.v, with the methods of their prototypes.

fn (mut r JsRealm) collection_construct(is_map bool, iterable JsAny) ?JsAny {
	v := js_object_of(&JsObject{
		kind:  if is_map { .map_ } else { .set_ }
		proto: js_builtin_ref(if is_map { 'Map.prototype' } else { 'Set.prototype' })
		data:  &JsData{}
	})
	if stv_is_nullish(iterable) {
		return v
	}
	// What the prototype has now is what adds the entries.
	add := r.get(v, if is_map { 'set' } else { 'add' })?
	if add.kind != .function_ {
		return none
	}
	usual := js_function_name(add) in ['Map.prototype.set', 'Set.prototype.add']
	mut d := v.object.data
	for item in r.iterate(iterable)? {
		mut entry := [item]
		if is_map {
			if !stv_is_object(item) {
				return none
			}
			entry = [r.get_at(item, 0)?, r.get_at(item, 1)?]
		}
		if usual {
			d.set_entry(entry[0], entry[entry.len - 1])
		} else {
			r.call(add, v, entry)?
		}
	}
	return v
}

// js_collection_key is a key as Map and Set keep it: -0 becomes +0.
fn js_collection_key(v JsAny) JsAny {
	return if v.kind == .number_ && v.number == 0 { js_any_number(0) } else { v }
}

// js_place_key is a text that only the same keys (SameValueZero) have.
fn js_place_key(v JsAny) string {
	return match v.kind {
		.undefined_, .hole_ {
			'u'
		}
		.null_ {
			'l'
		}
		.boolean_ {
			if v.boolean { 't' } else { 'f' }
		}
		.number_ {
			if math.is_nan(v.number) {
				'n'
			} else {
				'n' + math.f64_bits(js_collection_key(v).number).str()
			}
		}
		.string_ {
			's' + stv_key_string(js_units(v))
		}
		.bigint_ {
			'i${v.bigint.signum}:' + js_bigint_limbs(v.bigint).map(it.hex()).join('.')
		}
		.symbol_ {
			'y' + v.symbol.key
		}
		else {
			line := js_ref(v).line()
			if line >= 0 { 'b${line}' } else { 'o' + u64(voidptr(v.object)).str() }
		}
	}
}

// place is where the entry of a key is, or -1.
fn (mut d JsData) place(key JsAny) int {
	if d.entry_keys.len <= 16 {
		for i, known in d.entry_keys {
			if !d.deleted[i] && stv_same_value_zero(known, key) {
				return i
			}
		}
		return -1
	}
	if !d.hashed {
		d.hashed = true
		d.places = map[string]int{}
		for i, known in d.entry_keys {
			if !d.deleted[i] {
				d.places[js_place_key(known)] = i
			}
		}
	}
	return d.places[js_place_key(key)] or { -1 }
}

fn (mut d JsData) set_entry(key JsAny, value JsAny) {
	at := d.place(key)
	if at >= 0 {
		d.entry_values[at] = value
		return
	}
	d.entry_keys << js_collection_key(key)
	d.entry_values << value
	d.deleted << false
	d.size++
	if d.hashed {
		d.places[js_place_key(key)] = d.entry_keys.len - 1
	}
}

fn (mut d JsData) delete_entry(key JsAny) bool {
	at := d.place(key)
	if at < 0 {
		return false
	}
	d.deleted[at] = true
	d.size--
	if d.hashed {
		d.places.delete(js_place_key(key))
	}
	return true
}

fn (mut d JsData) clear_entries() {
	// The iterators in progress go on after the deleted entries.
	for i in 0 .. d.deleted.len {
		d.deleted[i] = true
	}
	d.size = 0
	d.places = map[string]int{}
}

fn (mut r JsRealm) collection_method(class string, name string, this JsAny, args []JsAny) ?JsAny {
	is_map := class == 'Map'
	if this.kind != (if is_map { JsAnyKind.map_ } else { JsAnyKind.set_ }) {
		return none
	}
	mut o := js_loaded(this)
	mut d := o.data
	key := js_arg(args, 0)
	value := js_arg(args, 1)
	match name {
		'get' {
			at := d.place(key)
			return if at < 0 { JsAny{} } else { d.entry_values[at] }
		}
		'has' {
			return js_any_bool(d.place(key) >= 0)
		}
		'set', 'add' {
			d.set_entry(key, if is_map { value } else { key })
			return this
		}
		'delete' {
			return js_any_bool(d.delete_entry(key))
		}
		'clear' {
			d.clear_entries()
			return JsAny{}
		}
		'keys', 'values', 'entries' {
			return js_new_iterator(class, name, this)
		}
		'forEach' {
			if key.kind != .function_ {
				return none
			}
			for i := 0; i < d.entry_keys.len; i++ {
				if !d.deleted[i] {
					r.step(1)?
					item := if is_map { d.entry_values[i] } else { d.entry_keys[i] }
					r.call(key, value, [item, d.entry_keys[i], this])?
				}
			}
			return JsAny{}
		}
		'getOrInsert', 'getOrInsertComputed' {
			computed := name == 'getOrInsertComputed'
			if computed && value.kind != .function_ {
				return none
			}
			at := d.place(key)
			if at >= 0 {
				return d.entry_values[at]
			}
			added := if computed {
				r.call(value, JsAny{}, [js_collection_key(key)])?
			} else {
				value
			}
			d.set_entry(key, added)
			return added
		}
		else {
			return r.set_operation(name, mut d, key)
		}
	}
}

// set_operation is a method of Set.prototype that takes another set, or an object like one
// (GetSetRecord).
fn (mut r JsRealm) set_operation(name string, mut d JsData, other JsAny) ?JsAny {
	if !stv_is_object(other) {
		return none
	}
	number := r.to_number(r.get(other, 'size')?)?
	if math.is_nan(number) || r.to_integer(js_any_number(number))? < 0 {
		return none
	}
	has := r.get(other, 'has')?
	keys := r.get(other, 'keys')?
	if has.kind != .function_ || keys.kind != .function_ {
		return none
	}
	size := math.trunc(number)
	// The ones that walk the set itself, asking the other one.
	walks := name == 'isSubsetOf'
		|| (name in ['difference', 'intersection', 'isDisjointFrom'] && f64(d.size) <= size)
	if (name == 'isSubsetOf' && f64(d.size) > size) || (name == 'isSupersetOf' && f64(d.size) < size) {
		return js_any_bool(false)
	}
	out := r.collection_construct(false, JsAny{})?
	mut to := out.object.data
	if !walks && name != 'intersection' {
		for i, key in d.entry_keys {
			if !d.deleted[i] {
				to.set_entry(key, key)
			}
		}
	}
	if walks {
		for i := 0; i < d.entry_keys.len; i++ {
			if d.deleted[i] {
				continue
			}
			r.step(1)?
			key := d.entry_keys[i]
			found := stv_to_boolean(r.call(has, other, [key])?)
			match name {
				'isSubsetOf' {
					if !found {
						return js_any_bool(false)
					}
				}
				'isDisjointFrom' {
					if found {
						return js_any_bool(false)
					}
				}
				else {
					if found == (name == 'intersection') {
						to.set_entry(key, key)
					}
				}
			}
		}
		return if name.starts_with('is') { js_any_bool(true) } else { out }
	}
	iterator := r.call(keys, other, [])?
	if !stv_is_object(iterator) {
		return none
	}
	next := r.get(iterator, 'next')?
	for {
		step := r.next_step(iterator, next)?
		if step.done {
			break
		}
		r.step(1)?
		key := step.value
		found := d.place(key) >= 0
		match name {
			'union' {
				to.set_entry(key, key)
			}
			'intersection' {
				if found {
					to.set_entry(key, key)
				}
			}
			'difference' {
				to.delete_entry(key)
			}
			'symmetricDifference' {
				if found {
					to.delete_entry(key)
				} else {
					to.set_entry(key, key)
				}
			}
			else {
				// isSupersetOf stops at a key the set does not have, isDisjointFrom at one it has.
				if found == (name == 'isDisjointFrom') {
					r.close_iterator(iterator)?
					return js_any_bool(false)
				}
			}
		}
	}
	return if name.starts_with('is') { js_any_bool(true) } else { out }
}
