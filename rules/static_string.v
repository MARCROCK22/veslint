module rules

import jsregexp
import math

// The functions of String and String.prototype for static_value.v.

// js_html_methods are the methods of Annex B that write an element: its tag and its attribute.
const js_html_methods = {
	'anchor':    ['a', 'name']
	'big':       ['big', '']
	'blink':     ['blink', '']
	'bold':      ['b', '']
	'fixed':     ['tt', '']
	'fontcolor': ['font', 'color']
	'fontsize':  ['font', 'size']
	'italics':   ['i', '']
	'link':      ['a', 'href']
	'small':     ['small', '']
	'strike':    ['strike', '']
	'sub':       ['sub', '']
	'sup':       ['sup', '']
}

fn (mut r JsRealm) string_function(name string, args []JsAny) ?JsAny {
	match name {
		'fromCharCode' {
			mut units := []u16{cap: args.len}
			for a in args {
				units << u16(stv_to_uint32(r.to_number(a)?) & 0xffff)
			}
			return js_any_string(units)
		}
		'fromCodePoint' {
			mut units := []u16{cap: args.len}
			for a in args {
				n := r.to_number(a)?
				if math.is_nan(n) || n != math.trunc(n) || n < 0 || n > 0x10FFFF {
					return none
				}
				jsregexp.append_utf16(mut units, u32(n))
			}
			return js_any_string(units)
		}
		'raw' {
			literals := js_to_object(r.get(js_to_object(js_arg(args, 0))?, 'raw')?)?
			count := r.length_of(literals)?
			mut out := JsTextBuilder{}
			for i := f64(0); i < count; i++ {
				r.step(1)?
				out.add(r.to_string(r.get_at(literals, i)?)?)?
				if i + 1 < count && i + 1 < args.len {
					out.add(r.to_string(args[int(i) + 1])?)?
				}
			}
			return out.finish()
		}
		else {
			return none
		}
	}
}

fn (mut r JsRealm) to_length(v JsAny) ?f64 {
	return math.min(math.max(r.to_integer(v)?, 0), js_max_integer)
}

// is_regexp ports IsRegExp.
fn (mut r JsRealm) is_regexp(v JsAny) ?bool {
	if !stv_is_object(v) {
		return false
	}
	matcher := r.get(v, js_key_match)?
	return if js_is_undefined(matcher) { v.kind == .regexp_ } else { stv_to_boolean(matcher) }
}

fn (mut r JsRealm) string_method(name string, this JsAny, args []JsAny) ?JsAny {
	a := js_arg(args, 0)
	b := js_arg(args, 1)
	if name in ['toString', 'valueOf'] {
		return js_this_primitive(this, .string_)
	}
	if stv_is_nullish(this) {
		return none
	}
	if name in ['match', 'matchAll', 'replace', 'replaceAll', 'search', 'split'] {
		return r.string_search(name, this, a, b)
	}
	s := r.to_string(this)?
	length := js_string_length(s)
	if html := js_html_methods[name] {
		mut out := '<' + html[0]
		if html[1] == '' {
			return js_concat(js_concat(js_any_text(out + '>'), s)?, js_any_text('</${html[0]}>'))
		}
		mut value := []u16{}
		for unit in r.to_units(a)? {
			if unit == `"` {
				value << utf16_units('&quot;')
			} else {
				value << unit
			}
		}
		start := js_concat(js_any_text(out + ' ' + html[1] + '="'), js_any_string(value))?
		return js_concat(js_concat(js_concat(start, js_any_text('">'))?, s)?, js_any_text('</${html[0]}>'))
	}
	match name {
		'at' {
			n := r.to_integer(a)?
			k := if n < 0 { f64(length) + n } else { n }
			return if k < 0 || k >= length {
				JsAny{}
			} else {
				js_any_string([js_string_at(s, int(k))])
			}
		}
		'charAt', 'charCodeAt', 'codePointAt' {
			position := r.to_integer(a)?
			if position < 0 || position >= length {
				return match name {
					'charAt' { js_any_string([]) }
					'charCodeAt' { js_any_number(math.nan()) }
					else { JsAny{} }
				}
			}
			i := int(position)
			unit := js_string_at(s, i)
			if name == 'charAt' {
				return js_any_string([unit])
			}
			if name == 'codePointAt' && unit >= 0xd800 && unit <= 0xdbff && i + 1 < length {
				next := js_string_at(s, i + 1)
				if next >= 0xdc00 && next <= 0xdfff {
					return js_any_number(0x10000 + ((u32(unit) - 0xd800) << 10) + (u32(next) - 0xdc00))
				}
			}
			return js_any_number(unit)
		}
		'concat' {
			mut out := s
			for arg in args {
				out = js_concat(out, r.to_string(arg)?)?
			}
			return out
		}
		'endsWith', 'startsWith', 'includes' {
			if r.is_regexp(a)? {
				return none
			}
			search := r.to_string(a)?
			if name == 'endsWith' {
				end := if js_is_undefined(b) { length } else { stv_clamp(r.to_integer(b)?, length) }
				return js_any_bool(js_string_has_at(s, search, end - js_string_length(search)))
			}
			start := stv_clamp(r.to_integer(b)?, length)
			return js_any_bool(if name == 'startsWith' {
				js_string_has_at(s, search, start)
			} else {
				js_string_index_of(s, search, start) >= 0
			})
		}
		'indexOf' {
			search := r.to_string(a)?
			return js_any_number(js_string_index_of(s, search, stv_clamp(r.to_integer(b)?, length)))
		}
		'lastIndexOf' {
			search := r.to_string(a)?
			n := r.to_number(b)?
			from := if math.is_nan(n) { length } else { stv_clamp(math.trunc(n), length) }
			return js_any_number(js_string_last_index_of(s, search, from))
		}
		'padEnd', 'padStart' {
			wanted := r.to_length(a)?
			if wanted <= length {
				return s
			}
			fill := if js_is_undefined(b) { js_any_text(' ') } else { r.to_string(b)? }
			size := js_string_length(fill)
			if size == 0 {
				return s
			}
			if wanted > js_max_string {
				return none
			}
			missing := int(wanted) - length
			mut pad := js_repeat(fill, missing / size)?
			pad = js_concat(pad, js_slice(fill, 0, missing % size))?
			return if name == 'padStart' { js_concat(pad, s)? } else { js_concat(s, pad)? }
		}
		'repeat' {
			n := r.to_integer(a)?
			if n < 0 || math.is_inf(n, 1) {
				return none
			}
			if length == 0 {
				return s
			}
			return if n > js_max_string { none } else { js_repeat(s, int(n)) }
		}
		'slice' {
			from := stv_relative(r.to_integer(a)?, length)
			to := if js_is_undefined(b) { length } else { stv_relative(r.to_integer(b)?, length) }
			return js_slice(s, from, to)
		}
		'substring' {
			from := stv_clamp(r.to_integer(a)?, length)
			to := if js_is_undefined(b) { length } else { stv_clamp(r.to_integer(b)?, length) }
			return js_slice(s, math.min(from, to), math.max(from, to))
		}
		'substr' {
			from := stv_relative(r.to_integer(a)?, length)
			size := if js_is_undefined(b) { length } else { stv_clamp(r.to_integer(b)?, length) }
			return js_slice(s, from, math.min(length, from + size))
		}
		'toUpperCase' {
			return js_checked_string(jsregexp.js_to_upper(js_units(s)))
		}
		'toLowerCase' {
			return js_checked_string(jsregexp.js_to_lower(js_units(s)))
		}
		'toLocaleUpperCase', 'toLocaleLowerCase' {
			// Of the default locale, which is taken to be one with the rules of the root.
			locale := r.locale_list(a)?
			return js_checked_string(js_locale_case(js_units(s), locale, name == 'toLocaleUpperCase'))
		}
		'normalize' {
			form := if js_is_undefined(a) { 'NFC' } else { r.to_text(a)? }
			if form !in ['NFC', 'NFD', 'NFKC', 'NFKD'] {
				return none
			}
			return js_checked_string(js_normalize(js_units(s), form))
		}
		'localeCompare' {
			other := r.to_string(a)?
			r.locale_list(b)?
			return js_any_number(js_locale_compare(stv_key_string(js_units(s)), stv_key_string(js_units(other))))
		}
		'trim' {
			return js_trim_string(s, true, true)
		}
		'trimStart' {
			return js_trim_string(s, true, false)
		}
		'trimEnd' {
			return js_trim_string(s, false, true)
		}
		'isWellFormed', 'toWellFormed' {
			mut units := js_units(s)
			mut well := true
			for i := 0; i < units.len; i++ {
				if units[i] >= 0xd800 && units[i] <= 0xdfff {
					if js_code_point_size(units, i) == 2 {
						i++
						continue
					}
					if well {
						well = false
						units = units.clone()
					}
					units[i] = 0xfffd
				}
			}
			return if name == 'isWellFormed' {
				js_any_bool(well)
			} else if well {
				s
			} else {
				js_any_string(units)
			}
		}
		'[Symbol.iterator]' {
			return js_new_iterator('String', '', s)
		}
		else {
			return none
		}
	}
}

// js_checked_string is a string that a method wrote: none for the RangeError of one too long.
fn js_checked_string(units []u16) ?JsAny {
	return if units.len > js_max_string { none } else { js_any_string(units) }
}

// locale_list ports CanonicalizeLocaleList for what a function that takes the locales of a text is
// given: none for its TypeError and for the RangeError of a tag that is not one; the first locale,
// or '' for none.
fn (mut r JsRealm) locale_list(v JsAny) ?string {
	if js_is_undefined(v) {
		return ''
	}
	mut tags := []string{}
	if v.kind == .string_ {
		tags << js_string_text(v)
	} else {
		o := js_to_object(v)?
		length := r.length_of(o)?
		for k := r.next_index(o, 0, length); k < length; k = r.next_index(o, k + 1, length) {
			r.step(1)?
			item := r.get_at(o, k)?
			if item.kind != .string_ && !stv_is_object(item) {
				return none
			}
			tags << r.to_text(item)?
		}
	}
	for tag in tags {
		if !js_is_language_tag(tag) {
			return none
		}
	}
	return if tags.len > 0 { tags[0].to_lower() } else { '' }
}

// js_is_language_tag ports IsStructurallyValidLanguageTag (a Unicode locale identifier of UTS 35).
fn js_is_language_tag(tag string) bool {
	parts := tag.to_lower().split('-')
	for part in parts {
		if part.len == 0 || part.len > 8 || !part.bytes().all(it.is_letter() || it.is_digit()) {
			return false
		}
	}
	is_word := fn (s string) bool {
		return s.bytes().all(it.is_letter())
	}
	// js_language_id: where the language, the script, the region and the variants from `i` on end.
	language_id := fn [parts, is_word] (start int) int {
		mut i := start
		if i >= parts.len || parts[i].len < 2 || parts[i].len == 4 || !is_word(parts[i]) {
			return -1
		}
		i++
		if i < parts.len && parts[i].len == 4 && is_word(parts[i]) {
			i++
		}
		if i < parts.len && ((parts[i].len == 2 && is_word(parts[i]))
			|| (parts[i].len == 3 && parts[i].bytes().all(it.is_digit()))) {
			i++
		}
		mut variants := []string{}
		for i < parts.len && (parts[i].len >= 5 || (parts[i].len == 4 && parts[i][0].is_digit())) {
			if parts[i] in variants {
				return -1
			}
			variants << parts[i]
			i++
		}
		return i
	}
	mut i := language_id(0)
	if i < 0 {
		return false
	}
	mut singletons := []string{}
	for i < parts.len {
		singleton := parts[i]
		if singleton.len != 1 || singleton in singletons {
			return false
		}
		singletons << singleton
		i++
		start := i
		if singleton == 'x' {
			return i < parts.len
		}
		if singleton == 't' {
			if i < parts.len && parts[i].len != 1 && is_word(parts[i]) {
				i = language_id(i)
				if i < 0 {
					return false
				}
			}
			for i < parts.len && parts[i].len == 2 {
				if !parts[i][0].is_letter() || !parts[i][1].is_digit() {
					return false
				}
				i++
				first := i
				for i < parts.len && parts[i].len > 2 {
					i++
				}
				if i == first {
					return false
				}
			}
		} else if singleton == 'u' {
			for i < parts.len && parts[i].len > 2 {
				i++
			}
			for i < parts.len && parts[i].len == 2 {
				if !parts[i][1].is_letter() {
					return false
				}
				i++
				for i < parts.len && parts[i].len > 2 {
					i++
				}
			}
		} else {
			for i < parts.len && parts[i].len > 1 {
				i++
			}
		}
		if i == start {
			return false
		}
	}
	return true
}

// js_locale_case is the case mapping of a locale: Turkish and Azerbaijani have a dotless i, and the
// other ones with rules of their own (Lithuanian) only differ in combining dots. No expression can
// see more of the result than whether it is empty.
fn js_locale_case(units []u16, locale string, upper bool) []u16 {
	mut source := units.clone()
	if locale.all_before('-') in ['tr', 'az'] {
		source = units.map(if upper && it == `i` {
			u16(0x130)
		} else if !upper && it == `I` {
			u16(0x131)
		} else {
			it
		})
	}
	return if upper { jsregexp.js_to_upper(source) } else { jsregexp.js_to_lower(source) }
}

// string_search is a method that takes a RegExp or anything with the method of its symbol.
fn (mut r JsRealm) string_search(name string, this JsAny, a JsAny, b JsAny) ?JsAny {
	key := match name {
		'match' { js_key_match }
		'matchAll' { js_key_match_all }
		'search' { js_key_search }
		'split' { js_key_split }
		else { js_key_replace }
	}
	if stv_is_object(a) {
		if name in ['matchAll', 'replaceAll'] && r.is_regexp(a)? {
			flags := r.get(a, 'flags')?
			if stv_is_nullish(flags) || u16(`g`) !in r.to_units(flags)? {
				return none
			}
		}
		method := r.method(a, key)?
		if method.kind == .function_ {
			return r.call(method, a, if name in ['match', 'matchAll', 'search'] {
				[this]
			} else {
				[this, b]
			})
		}
	}
	s := r.to_string(this)?
	if name in ['match', 'matchAll', 'search'] {
		mut pattern := []JsAny{}
		pattern << a
		if name == 'matchAll' {
			pattern << js_any_text('g')
		}
		re := r.regexp_construct(pattern, true)?
		return r.invoke(re, key, [s])
	}
	if name == 'split' {
		limit := if js_is_undefined(b) { u32(0xffffffff) } else { stv_to_uint32(r.to_number(b)?) }
		separator := r.to_string(a)?
		if limit == 0 {
			return js_new_array([])
		}
		if js_is_undefined(a) {
			return js_new_array([s])
		}
		size := js_string_length(separator)
		length := js_string_length(s)
		mut out := []JsAny{}
		if size == 0 {
			for i in 0 .. length {
				if u32(out.len) == limit {
					break
				}
				if out.len >= js_max_elements {
					return none
				}
				out << js_any_string([js_string_at(s, i)])
			}
			return js_new_array(out)
		}
		mut from := 0
		for {
			at := js_string_index_of(s, separator, from)
			if at < 0 {
				break
			}
			out << js_slice(s, from, at)
			if u32(out.len) == limit {
				return js_new_array(out)
			}
			from = at + size
		}
		out << js_slice(s, from, length)
		return js_new_array(out)
	}
	search := r.to_string(a)?
	replacement := if b.kind == .function_ { b } else { r.to_string(b)? }
	mut out := JsTextBuilder{}
	size := js_string_length(search)
	mut end := 0
	mut from := 0
	for {
		at := js_string_index_of(s, search, from)
		if at < 0 {
			break
		}
		r.step(1)?
		out.add(js_slice(s, end, at))?
		out.add(if b.kind == .function_ {
			r.to_string(r.call(b, JsAny{}, [search, js_any_number(at), s])?)?
		} else {
			r.substitution(search, s, at, [], JsAny{}, replacement)?
		})?
		end = at + size
		from = at + math.max(size, 1)
		if name == 'replace' {
			break
		}
	}
	out.add(js_slice(s, end, js_string_length(s)))?
	return out.finish()
}

// substitution ports GetSubstitution: the text `template` stands for, for a match at `position`.
// `captures` are the ones of the match, and `groups` the object of the named ones, or undefined.
fn (mut r JsRealm) substitution(matched JsAny, s JsAny, position int, captures []JsAny, groups JsAny, template JsAny) ?JsAny {
	if js_string_index_of(template, js_any_text('$'), 0) < 0 {
		return template
	}
	t := js_units(template)
	mut out := JsTextBuilder{}
	mut i := 0
	for i < t.len {
		if t[i] != `$` || i + 1 >= t.len {
			out.units << t[i]
			i++
			continue
		}
		next := t[i + 1]
		mut size := 2
		mut text := JsAny{}
		if next == `$` {
			text = js_any_text('$')
		} else if next == `&` {
			text = matched
		} else if next == u16(96) {
			text = js_slice(s, 0, position)
		} else if next == `'` {
			text = js_slice(s, math.min(position + js_string_length(matched), js_string_length(s)),
				js_string_length(s))
		} else if next >= `0` && next <= `9` {
			// Two digits when there are that many captures, or else one.
			mut index := int(next - `0`)
			if i + 2 < t.len && t[i + 2] >= `0` && t[i + 2] <= `9` {
				two := index * 10 + int(t[i + 2] - `0`)
				if two <= captures.len {
					index = two
					size = 3
				}
			}
			if index >= 1 && index <= captures.len {
				text = captures[index - 1]
				if js_is_undefined(text) {
					text = js_any_string([])
				}
			} else {
				size = 2
				text = js_any_string(t[i..i + 2])
			}
		} else if next == `<` && !js_is_undefined(groups) {
			mut end := i + 2
			for end < t.len && t[end] != `>` {
				end++
			}
			if end < t.len {
				capture := r.get(groups, stv_key_string(t[i + 2..end]))?
				text = if js_is_undefined(capture) {
					js_any_string([])
				} else {
					r.to_string(capture)?
				}
				size = end + 1 - i
			}
		}
		if text.kind != .string_ {
			out.units << t[i]
			i++
			continue
		}
		out.add(text)?
		i += size
	}
	return out.finish()
}
