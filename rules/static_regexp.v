module rules

import jsregexp

// The functions of RegExp and RegExp.prototype for static_value.v, over the matcher of jsregexp.

// regexp_construct ports RegExp(pattern, flags) and `new RegExp(…)`; none for its SyntaxError.
fn (mut r JsRealm) regexp_construct(args []JsAny, is_new bool) ?JsAny {
	pattern := js_arg(args, 0)
	flags := js_arg(args, 1)
	is_regexp := r.is_regexp(pattern)?
	if !is_new && is_regexp && js_is_undefined(flags) {
		constructor := r.get(pattern, 'constructor')?
		if js_function_name(constructor) == 'RegExp' {
			return pattern
		}
	}
	mut source := pattern
	mut wanted := flags
	if pattern.kind == .regexp_ {
		value := js_regexp(pattern)
		source = js_any_string(value.pattern)
		if js_is_undefined(flags) {
			wanted = js_any_text(value.flags)
		}
	} else if is_regexp {
		source = r.get(pattern, 'source')?
		if js_is_undefined(flags) {
			wanted = r.get(pattern, 'flags')?
		}
	}
	units := if js_is_undefined(source) { []u16{} } else { r.to_units(source)? }
	text := if js_is_undefined(wanted) { '' } else { r.to_text(wanted)? }
	return js_new_regexp(jsregexp.regexp_new(units, text)?)
}

// regexp_getter is a getter of RegExp.prototype.
fn (mut r JsRealm) regexp_getter(name string, this JsAny) ?JsAny {
	if name == 'flags' {
		if !stv_is_object(this) {
			return none
		}
		mut text := ''
		for flag, property in {
			'd': 'hasIndices'
			'g': 'global'
			'i': 'ignoreCase'
			'm': 'multiline'
			's': 'dotAll'
			'u': 'unicode'
			'v': 'unicodeSets'
			'y': 'sticky'
		} {
			if stv_to_boolean(r.get(this, property)?) {
				text += flag
			}
		}
		return js_any_text(text)
	}
	if this.kind != .regexp_ {
		if this.kind == .object_ && js_same_ref(js_ref(this), js_builtin_ref('RegExp.prototype')) {
			return if name == 'source' { js_any_text('(?:)') } else { JsAny{} }
		}
		return none
	}
	value := js_regexp(this)
	if name == 'source' {
		return js_any_string(value.source)
	}
	return js_any_bool(value.flags.contains(match name {
		'dotAll' { 's' }
		'global' { 'g' }
		'hasIndices' { 'd' }
		'ignoreCase' { 'i' }
		'multiline' { 'm' }
		'sticky' { 'y' }
		'unicode' { 'u' }
		else { 'v' }
	}))
}

// js_advance_index ports AdvanceStringIndex.
fn js_advance_index(s []u16, index f64, unicode bool) f64 {
	return if unicode && index < s.len {
		index + js_code_point_size(s, int(index))
	} else {
		index + 1
	}
}

// regexp_input gives the characters a regular expression reads of a string: its code points in
// the `u` and `v` modes, with the unit each one starts at, and its units without them. The last ones are
// kept for the next search in the same string.
fn (mut r JsRealm) regexp_input(s JsAny, unicode bool) {
	if r.input == s.text && r.input_points == unicode {
		return
	}
	units := js_units(s)
	r.input = s.text
	r.input_points = unicode
	r.input_chars = []u32{cap: units.len}
	r.input_starts = []int{}
	if !unicode {
		for unit in units {
			r.input_chars << u32(unit)
		}
		return
	}
	mut i := 0
	for i < units.len {
		r.input_starts << i
		if js_code_point_size(units, i) == 2 {
			r.input_chars << 0x10000 + ((u32(units[i]) - 0xd800) << 10) + (u32(units[i + 1]) - 0xdc00)
			i += 2
		} else {
			r.input_chars << u32(units[i])
			i++
		}
	}
	r.input_starts << units.len
}

// regexp_exec ports RegExpExec: the result of the `exec` of the object, whichever it is.
fn (mut r JsRealm) regexp_exec(rx JsAny, s JsAny) ?JsAny {
	exec := r.get(rx, 'exec')?
	if exec.kind == .function_ && js_function_name(exec) != 'RegExp.prototype.exec' {
		result := r.call(exec, rx, [s])?
		return if stv_is_object(result) || result.kind == .null_ { result } else { none }
	}
	return r.regexp_builtin_exec(rx, s)
}

// regexp_builtin_exec ports RegExpBuiltinExec.
fn (mut r JsRealm) regexp_builtin_exec(rx JsAny, s JsAny) ?JsAny {
	if rx.kind != .regexp_ {
		return none
	}
	mut d := js_loaded(rx).data
	last := r.to_length(r.get(rx, 'lastIndex')?)?
	flags := d.regexp.flags
	uses_last := flags.contains_u8(`g`) || flags.contains_u8(`y`)
	from := if uses_last { last } else { 0.0 }
	length := js_string_length(s)
	if from > length {
		r.put(rx, 'lastIndex', js_any_number(0))?
		return js_any_null()
	}
	if d.matcher == unsafe { nil } {
		matcher := jsregexp.js_regex_of(d.regexp) or { return none }
		d.matcher = &jsregexp.JsRegex{
			...matcher
		}
	}
	r.regexp_input(s, d.matcher.unicode)
	mut start := int(from)
	if d.matcher.unicode {
		// The code point that has that unit.
		mut low := 0
		mut high := r.input_starts.len - 1
		for low < high {
			middle := (low + high + 1) / 2
			if r.input_starts[middle] <= start {
				low = middle
			} else {
				high = middle - 1
			}
		}
		start = low
	}
	slots := d.matcher.match_at(r.input_chars, start, flags.contains_u8(`y`)) or { return none }
	if slots.len == 0 {
		if uses_last {
			r.put(rx, 'lastIndex', js_any_number(0))?
		}
		return js_any_null()
	}
	mut places := slots.clone()
	if d.matcher.unicode {
		for i, place in slots {
			places[i] = if place < 0 { -1 } else { r.input_starts[place] }
		}
	}
	if uses_last {
		r.put(rx, 'lastIndex', js_any_number(places[1]))?
	}
	mut captures := []JsAny{cap: places.len / 2}
	mut indices := []JsAny{}
	for i := 0; i < places.len; i += 2 {
		// A capture whose end was not reached did not take part.
		there := places[i] >= 0 && places[i + 1] >= 0
		captures << if there { js_slice(s, places[i], places[i + 1]) } else { JsAny{} }
		if flags.contains_u8(`d`) {
			indices << if there {
				js_new_array([js_any_number(places[i]), js_any_number(places[i + 1])])
			} else {
				JsAny{}
			}
		}
	}
	out := js_new_array(captures)
	mut o := out.object
	o.add_slot('index', JsSlot{ value: js_any_number(places[0]), flags: js_usual })
	o.add_slot('input', JsSlot{ value: s, flags: js_usual })
	o.add_slot('groups', JsSlot{ value: js_named_groups(d.matcher.names, captures), flags: js_usual })
	if flags.contains_u8(`d`) {
		places_ := js_new_array(indices)
		mut p := places_.object
		p.add_slot('groups', JsSlot{ value: js_named_groups(d.matcher.names, indices), flags: js_usual })
		o.add_slot('indices', JsSlot{ value: places_, flags: js_usual })
	}
	return out
}

// js_named_groups is the `groups` of a match: undefined without named groups. Of the groups of one
// name, the one that took part.
fn js_named_groups(names []jsregexp.JsRegexGroup, captures []JsAny) JsAny {
	if names.len == 0 {
		return JsAny{}
	}
	groups := js_new_object()
	mut o := groups.object
	o.proto = JsRef{}
	for group in names {
		mut value := JsAny{}
		for index in group.indexes {
			if !js_is_undefined(captures[index]) {
				value = captures[index]
			}
		}
		o.add_slot(group.name, JsSlot{ value: value, flags: js_usual })
	}
	return groups
}

// regexp_species ports SpeciesConstructor(rx, %RegExp%) and the construction with the flags.
fn (mut r JsRealm) regexp_species(rx JsAny, flags JsAny) ?JsAny {
	mut c := r.get(rx, 'constructor')?
	if js_is_undefined(c) {
		return r.regexp_construct([rx, flags], true)
	}
	if !stv_is_object(c) {
		return none
	}
	c = r.get(c, js_key_species)?
	if stv_is_nullish(c) {
		return r.regexp_construct([rx, flags], true)
	}
	return r.construct(c, [rx, flags], c)
}

fn (mut r JsRealm) regexp_method(name string, this JsAny, args []JsAny) ?JsAny {
	if !stv_is_object(this) {
		return none
	}
	a := js_arg(args, 0)
	match name {
		'exec' {
			if this.kind != .regexp_ {
				return none
			}
			return r.regexp_builtin_exec(this, r.to_string(a)?)
		}
		'test' {
			return js_any_bool(r.regexp_exec(this, r.to_string(a)?)?.kind != .null_)
		}
		'toString' {
			source := r.to_string(r.get(this, 'source')?)?
			flags := r.to_string(r.get(this, 'flags')?)?
			return js_concat(js_concat(js_concat(js_any_text('/'), source)?, js_any_text('/'))?, flags)
		}
		'compile' {
			if this.kind != .regexp_ {
				return none
			}
			flags := js_arg(args, 1)
			if a.kind == .regexp_ && !js_is_undefined(flags) {
				return none
			}
			source := if a.kind == .regexp_ { js_any_string(js_regexp(a).pattern) } else { a }
			wanted := if a.kind == .regexp_ { js_any_text(js_regexp(a).flags) } else { flags }
			value := jsregexp.regexp_new(if js_is_undefined(source) {
				[]u16{}
			} else {
				r.to_units(source)?
			}, if js_is_undefined(wanted) { '' } else { r.to_text(wanted)? })?
			mut o := r.heap(js_ref(this))
			o.data.regexp = value
			o.data.matcher = unsafe { nil }
			r.put(this, 'lastIndex', js_any_number(0))?
			return this
		}
		'[Symbol.match]' {
			s := r.to_string(a)?
			flags := r.to_text(r.get(this, 'flags')?)?
			if !flags.contains_u8(`g`) {
				return r.regexp_exec(this, s)
			}
			unicode := flags.contains_u8(`u`) || flags.contains_u8(`v`)
			mut out := []JsAny{}
			for match_ in r.regexp_matches(this, s, unicode)? {
				out << r.to_string(r.get(match_, '0')?)?
			}
			return if out.len == 0 { js_any_null() } else { js_new_array(out) }
		}
		'[Symbol.matchAll]' {
			s := r.to_string(a)?
			flags := r.to_string(r.get(this, 'flags')?)?
			matcher := r.regexp_species(this, flags)?
			r.put(matcher, 'lastIndex', js_any_number(r.to_length(r.get(this, 'lastIndex')?)?))?
			text := js_string_text(flags)
			iterator := js_new_iterator('RegExp String', if !text.contains_u8(`g`) {
				''
			} else if text.contains_u8(`u`) || text.contains_u8(`v`) {
				'u'
			} else {
				'g'
			}, matcher)
			mut o := iterator.object
			o.data.inner = s
			return iterator
		}
		'[Symbol.search]' {
			s := r.to_string(a)?
			previous := r.get(this, 'lastIndex')?
			zero := js_any_number(0)
			if !stv_same_value(previous, zero) {
				r.put(this, 'lastIndex', zero)?
			}
			match_ := r.regexp_exec(this, s)?
			if !stv_same_value(r.get(this, 'lastIndex')?, previous) {
				r.put(this, 'lastIndex', previous)?
			}
			return if match_.kind == .null_ { js_any_number(-1) } else { r.get(match_, 'index')? }
		}
		'[Symbol.replace]' {
			return r.regexp_replace(this, r.to_string(a)?, js_arg(args, 1))
		}
		'[Symbol.split]' {
			return r.regexp_split(this, r.to_string(a)?, js_arg(args, 1))
		}
		else {
			return none
		}
	}
}

// regexp_matches gives the matches of a regular expression with the flag `g`, from the start.
fn (mut r JsRealm) regexp_matches(rx JsAny, s JsAny, unicode bool) ?[]JsAny {
	r.put(rx, 'lastIndex', js_any_number(0))?
	mut out := []JsAny{}
	for {
		r.step(1)?
		match_ := r.regexp_exec(rx, s)?
		if match_.kind == .null_ {
			break
		}
		if out.len >= js_max_elements {
			return none
		}
		out << match_
		if js_string_length(r.to_string(r.get(match_, '0')?)?) == 0 {
			last := r.to_length(r.get(rx, 'lastIndex')?)?
			r.put(rx, 'lastIndex', js_any_number(js_advance_index(js_units(s), last, unicode)))?
		}
	}
	return out
}

// regexp_replace ports RegExp.prototype[Symbol.replace].
fn (mut r JsRealm) regexp_replace(rx JsAny, s JsAny, replacement JsAny) ?JsAny {
	length := js_string_length(s)
	template := if replacement.kind == .function_ { replacement } else { r.to_string(replacement)? }
	flags := r.to_text(r.get(rx, 'flags')?)?
	mut matches := []JsAny{}
	if flags.contains_u8(`g`) {
		matches = r.regexp_matches(rx, s, flags.contains_u8(`u`) || flags.contains_u8(`v`))?
	} else {
		match_ := r.regexp_exec(rx, s)?
		if match_.kind != .null_ {
			matches << match_
		}
	}
	mut out := JsTextBuilder{}
	mut next := 0
	for match_ in matches {
		count := int(r.length_of(match_)?)
		matched := r.to_string(r.get(match_, '0')?)?
		position := stv_clamp(r.to_integer(r.get(match_, 'index')?)?, length)
		mut captures := []JsAny{}
		for n in 1 .. count {
			capture := r.get_at(match_, n)?
			captures << if js_is_undefined(capture) { capture } else { r.to_string(capture)? }
		}
		groups := r.get(match_, 'groups')?
		text := if template.kind == .function_ {
			mut all := [matched]
			all << captures
			all << [js_any_number(position), s]
			if !js_is_undefined(groups) {
				all << groups
			}
			r.to_string(r.call(template, JsAny{}, all)?)?
		} else {
			named := if js_is_undefined(groups) { groups } else { js_to_object(groups)? }
			r.substitution(matched, s, position, captures, named, template)?
		}
		if position >= next {
			out.add(js_slice(s, next, position))?
			out.add(text)?
			next = position + js_string_length(matched)
		}
	}
	if next < length {
		out.add(js_slice(s, next, length))?
	}
	return out.finish()
}

// regexp_split ports RegExp.prototype[Symbol.split].
fn (mut r JsRealm) regexp_split(rx JsAny, s JsAny, limit JsAny) ?JsAny {
	flags := r.to_text(r.get(rx, 'flags')?)?
	unicode := flags.contains_u8(`u`) || flags.contains_u8(`v`)
	splitter := r.regexp_species(rx, js_any_text(if flags.contains_u8(`y`) {
		flags
	} else {
		flags + 'y'
	}))?
	count := if js_is_undefined(limit) {
		u32(0xffffffff)
	} else {
		stv_to_uint32(r.to_number(limit)?)
	}
	mut out := []JsAny{}
	if count == 0 {
		return js_new_array(out)
	}
	length := js_string_length(s)
	if length == 0 {
		return js_new_array(if r.regexp_exec(splitter, s)?.kind == .null_ { [s] } else { out })
	}
	mut from := 0
	mut at := f64(0)
	for at < length {
		r.step(1)?
		r.put(splitter, 'lastIndex', js_any_number(at))?
		match_ := r.regexp_exec(splitter, s)?
		if match_.kind == .null_ {
			at = js_advance_index(js_units(s), at, unicode)
			continue
		}
		end := stv_clamp(r.to_length(r.get(splitter, 'lastIndex')?)?, length)
		if end == from {
			at = js_advance_index(js_units(s), at, unicode)
			continue
		}
		out << js_slice(s, from, int(at))
		if u32(out.len) == count {
			return js_new_array(out)
		}
		from = end
		captures := int(r.length_of(match_)?)
		for i in 1 .. captures {
			out << r.get_at(match_, i)?
			if u32(out.len) == count {
				return js_new_array(out)
			}
		}
		at = from
	}
	out << js_slice(s, from, length)
	return js_new_array(out)
}

// regexp_escape ports RegExp.escape.
fn (mut r JsRealm) regexp_escape(v JsAny) ?JsAny {
	if v.kind != .string_ {
		return none
	}
	units := js_units(v)
	hex := '0123456789abcdef'
	mut out := []u16{}
	for i := 0; i < units.len; i++ {
		c := units[i]
		is_digit := c >= `0` && c <= `9`
		is_letter := (c >= `a` && c <= `z`) || (c >= `A` && c <= `Z`)
		if (i == 0 && (is_digit || is_letter)) || stv_ascii_in(c, ',-=<>#&!%:;@~\'`"') || c in [
			u16(0x20),
			0xa0,
		] {
			out << utf16_units('\\x')
			out << [u16(hex[c >> 4]), u16(hex[c & 15])]
		} else if stv_ascii_in(c, '^$\\.*+?()[]{}|/') {
			out << [u16(`\\`), c]
		} else if c >= 0x09 && c <= 0x0d {
			out << [u16(`\\`), u16('tnvfr'[c - 9])]
		} else if js_code_point_size(units, i) == 2 {
			out << units[i..i + 2]
			i++
		} else if is_js_space(rune(c)) || (c >= 0xd800 && c <= 0xdfff) {
			out << utf16_units('\\u')
			for shift := 12; shift >= 0; shift -= 4 {
				out << u16(hex[(c >> shift) & 15])
			}
		} else {
			out << c
		}
	}
	return js_any_string(out)
}
