module rules

import math

// JSON for static_value.v. Nothing here calls itself: a value can be nested as deep as an
// expression, and a text to parse deeper.

fn (mut r JsRealm) json_function(name string, args []JsAny) ?JsAny {
	a := js_arg(args, 0)
	match name {
		'stringify' {
			return r.json_stringify(a, js_arg(args, 1), js_arg(args, 2))
		}
		'parse' {
			// No expression can give it a reviver: what calls JSON.parse with two arguments gives it
			// an index of an array first, or JSON.parse itself.
			if js_arg(args, 1).kind == .function_ {
				return none
			}
			return js_json_parse(r.to_units(a)?)
		}
		'rawJSON' {
			units := r.to_units(a)?
			if units.len == 0 || units[0] in js_json_spaces || units.last() in js_json_spaces {
				return none
			}
			return if stv_is_object(js_json_parse(units)?) { none } else { js_new_opaque('') }
		}
		'isRawJSON' {
			// An object of rawJSON, which no expression reaches.
			return js_any_bool(false)
		}
		else {
			return none
		}
	}
}

const js_json_spaces = [u16(0x09), 0x0a, 0x0d, 0x20]

struct JsonLevel {
	v     JsAny
	array bool
	count int
	keys  []string
mut:
	at      int
	written bool
}

// json_stringify ports JSON.stringify.
fn (mut r JsRealm) json_stringify(value JsAny, replacer JsAny, space JsAny) ?JsAny {
	mut allowed := []string{}
	if replacer.kind == .array_ {
		length := r.length_of(replacer)?
		if length > js_max_elements {
			return none
		}
		for i in 0 .. int(length) {
			item := r.get_at(replacer, i)?
			if item.kind in [.string_, .number_]
				|| (item.kind == .wrapper_ && js_primitive(item).kind in [.string_, .number_]) {
				key := stv_key_string(r.to_units(item)?)
				if key !in allowed {
					allowed << key
				}
			}
		}
	}
	mut gap := JsAny{}
	mut wanted := space
	if space.kind == .wrapper_ {
		match js_primitive(space).kind {
			.number_ { wanted = js_any_number(r.to_number(space)?) }
			.string_ { wanted = r.to_string(space)? }
			else {}
		}
	}
	if wanted.kind == .number_ {
		gap = js_repeat(js_any_text(' '), stv_clamp(r.to_integer(wanted)?, 10))?
	} else if wanted.kind == .string_ {
		gap = js_slice(wanted, 0, math.min(js_string_length(wanted), 10))
	} else {
		gap = js_any_string([])
	}
	holder := js_new_object()
	r.create(holder, '', value)?
	mut out := JsTextBuilder{}
	first := r.json_value(holder, '', replacer)?
	if js_is_undefined(first) {
		return JsAny{}
	}
	mut levels := []JsonLevel{}
	r.json_open(first, replacer, allowed, mut levels, mut out)?
	for levels.len > 0 {
		mut level := unsafe { &levels[levels.len - 1] }
		if level.at >= level.count {
			array, written := level.array, level.written
			levels.pop()
			if written {
				js_json_line(gap, levels.len, mut out)?
			}
			out.units << if array { u16(`]`) } else { u16(`}`) }
			continue
		}
		r.step(1)?
		key := if level.array { level.at.str() } else { level.keys[level.at] }
		level.at++
		item := r.json_value(level.v, key, replacer)?
		if js_is_undefined(item) && !level.array {
			continue
		}
		if level.written {
			out.units << u16(`,`)
		}
		level.written = true
		js_json_line(gap, levels.len, mut out)?
		if !level.array {
			js_json_quote_units(stv_key_units(key), mut out)
			out.units << u16(`:`)
			if js_string_length(gap) > 0 {
				out.units << u16(` `)
			}
		}
		if js_is_undefined(item) {
			out.units << utf16_units('null')
		} else {
			r.json_open(item, replacer, allowed, mut levels, mut out)?
		}
		if out.units.len > js_rope_min {
			out.flush()?
		}
	}
	return out.finish()
}

fn js_json_line(gap JsAny, depth int, mut out JsTextBuilder) ? {
	if js_string_length(gap) > 0 {
		out.units << u16(`\n`)
		out.add(js_repeat(gap, depth)?)?
	}
}

// json_value is the first part of SerializeJSONProperty: the value to write, undefined for one that
// is left out.
fn (mut r JsRealm) json_value(holder JsAny, key string, replacer JsAny) ?JsAny {
	mut v := r.get(holder, key)?
	if stv_is_object(v) || v.kind == .bigint_ {
		to_json := r.get(v, 'toJSON')?
		if to_json.kind == .function_ {
			v = r.call(to_json, v, [js_key_value(key)])?
		}
	}
	if replacer.kind == .function_ {
		v = r.call(replacer, holder, [js_key_value(key), v])?
	}
	if v.kind == .wrapper_ {
		p := js_primitive(v)
		match p.kind {
			.number_ { v = js_any_number(r.to_number(v)?) }
			.string_ { v = r.to_string(v)? }
			.boolean_, .bigint_ { v = p }
			else {}
		}
	}
	if v.kind == .bigint_ {
		return none
	}
	return if v.kind in [.function_, .symbol_] { JsAny{} } else { v }
}

// json_open writes a value that is not an object or starts one that is.
fn (mut r JsRealm) json_open(v JsAny, replacer JsAny, allowed []string, mut levels []JsonLevel, mut out JsTextBuilder) ? {
	if !stv_is_object(v) {
		if v.kind == .string_ {
			js_json_quote_units(js_units(v), mut out)
		} else if v.kind == .number_ && (math.is_nan(v.number) || math.is_inf(v.number, 0)) {
			out.units << utf16_units('null')
		} else {
			out.add(r.to_string(v)?)?
		}
		return
	}
	for level in levels {
		if stv_same_object(level.v, v) {
			// A TypeError: the value is inside itself.
			return none
		}
	}
	if v.kind == .array_ {
		length := r.length_of(v)?
		if length > js_max_elements * 8 {
			// Past the longest string with `null` for each element.
			return none
		}
		out.units << u16(`[`)
		levels << JsonLevel{
			v:     v
			array: true
			count: int(length)
		}
		return
	}
	mut keys := allowed.clone()
	if replacer.kind != .array_ {
		keys = []string{}
		for key in r.own_keys(v) {
			if js_key_is_symbol(key) {
				continue
			}
			slot := r.own(js_ref(v), key) or { continue }
			if slot.flags & js_enumerable != 0 {
				keys << key
			}
		}
	}
	out.units << u16(`{`)
	levels << JsonLevel{
		v:     v
		keys:  keys
		count: keys.len
	}
}

// js_json_quote_units ports QuoteJSONString.
fn js_json_quote_units(s []u16, mut out JsTextBuilder) {
	hex := '0123456789abcdef'
	out.units << u16(`"`)
	for i := 0; i < s.len; i++ {
		c := s[i]
		if c == `"` || c == `\\` {
			out.units << [u16(`\\`), c]
		} else if c < 0x20 || (c >= 0xd800 && c <= 0xdfff) {
			if c >= 0xd800 && js_code_point_size(s, i) == 2 {
				out.units << [c, s[i + 1]]
				i++
				continue
			}
			short := match c {
				0x08 { `b` }
				0x09 { `t` }
				0x0a { `n` }
				0x0c { `f` }
				0x0d { `r` }
				else { `u` }
			}
			out.units << [u16(`\\`), u16(short)]
			if short == `u` {
				for shift := 12; shift >= 0; shift -= 4 {
					out.units << u16(hex[(c >> shift) & 15])
				}
			}
		} else {
			out.units << c
		}
	}
	out.units << u16(`"`)
}

struct JsonOpen {
	v     JsAny
	array bool
mut:
	key string
}

// js_json_parse ports JSON.parse of a text; none for its SyntaxError.
fn js_json_parse(s []u16) ?JsAny {
	mut open := []JsonOpen{}
	mut i := 0
	for {
		// A value.
		i = js_json_skip(s, i)
		if i >= s.len {
			return none
		}
		mut v := JsAny{}
		c := s[i]
		if c == `[` || c == `{` {
			v = if c == `[` { js_new_array([]) } else { js_new_object() }
			i = js_json_skip(s, i + 1)
			if i >= s.len {
				return none
			}
			closing := if c == `[` { u16(`]`) } else { u16(`}`) }
			if s[i] == closing {
				i++
			} else {
				open << JsonOpen{
					v:     v
					array: c == `[`
				}
				if c == `{` {
					open[open.len - 1].key, i = js_json_key(s, i)?
				}
				continue
			}
		} else if c == `"` {
			v, i = js_json_string(s, i)?
		} else if c == `-` || (c >= `0` && c <= `9`) {
			start := i
			if c == `-` {
				i++
			}
			digits := js_json_digits(s, i)
			if digits == 0 || (digits > 1 && s[i] == `0`) {
				return none
			}
			i += digits
			if i < s.len && s[i] == `.` {
				fraction := js_json_digits(s, i + 1)
				if fraction == 0 {
					return none
				}
				i += fraction + 1
			}
			if i < s.len && s[i] in [u16(`e`), `E`] {
				i++
				if i < s.len && s[i] in [u16(`+`), `-`] {
					i++
				}
				exponent := js_json_digits(s, i)
				if exponent == 0 {
					return none
				}
				i += exponent
			}
			v = js_any_number(js_string_to_number(stv_units_string(s[start..i])))
		} else {
			mut known := false
			for word in ['null', 'true', 'false'] {
				if i + word.len <= s.len && s[i..i + word.len] == utf16_units(word) {
					v = if word == 'null' { js_any_null() } else { js_any_bool(word == 'true') }
					i += word.len
					known = true
					break
				}
			}
			if !known {
				return none
			}
		}
		// What follows it: the end, or the next one of the innermost array or object.
		for {
			i = js_json_skip(s, i)
			if open.len == 0 {
				return if i == s.len { v } else { none }
			}
			mut level := unsafe { &open[open.len - 1] }
			mut o := unsafe { level.v.object }
			if level.array {
				o.elements << v
				o.length++
			} else {
				o.define(level.key, js_data_descriptor(v, js_usual))
			}
			if i >= s.len {
				return none
			}
			if s[i] == `,` {
				i = js_json_skip(s, i + 1)
				if !level.array {
					level.key, i = js_json_key(s, i)?
				}
				break
			}
			if s[i] != (if level.array { u16(`]`) } else { u16(`}`) }) {
				return none
			}
			i++
			v = level.v
			open.pop()
		}
	}
	return none
}

fn js_json_skip(s []u16, from int) int {
	mut i := from
	for i < s.len && s[i] in js_json_spaces {
		i++
	}
	return i
}

fn js_json_digits(s []u16, from int) int {
	mut i := from
	for i < s.len && s[i] >= `0` && s[i] <= `9` {
		i++
	}
	return i - from
}

// js_json_key reads a key and its `:`.
fn js_json_key(s []u16, from int) ?(string, int) {
	if from >= s.len || s[from] != `"` {
		return none
	}
	key, end := js_json_string(s, from)?
	i := js_json_skip(s, end)
	if i >= s.len || s[i] != `:` {
		return none
	}
	return stv_key_string(js_units(key)), i + 1
}

fn js_json_string(s []u16, from int) ?(JsAny, int) {
	mut out := []u16{}
	mut i := from + 1
	for i < s.len {
		c := s[i]
		i++
		if c == `"` {
			return js_any_string(out), i
		}
		if c < 0x20 {
			return none
		}
		if c != `\\` {
			out << c
			continue
		}
		if i >= s.len {
			return none
		}
		e := s[i]
		i++
		out << match e {
			`"`, `\\`, `/` {
				e
			}
			`b` {
				u16(0x08)
			}
			`f` {
				u16(0x0c)
			}
			`n` {
				u16(0x0a)
			}
			`r` {
				u16(0x0d)
			}
			`t` {
				u16(0x09)
			}
			`u` {
				if i + 4 > s.len || s[i..i + 4].any(stv_hex_value(it) < 0) {
					return none
				}
				mut unit := 0
				for h in s[i..i + 4] {
					unit = unit * 16 + stv_hex_value(h)
				}
				i += 4
				u16(unit)
			}
			else {
				return none
			}
		}
	}
	return none
}
