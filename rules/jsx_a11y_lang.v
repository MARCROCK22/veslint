module rules

// Port of the `jsx-a11y/lang` rule of eslint-plugin-jsx-a11y 6.10.2: the `lang` of `<html>` is a tag of
// the registry of languages (language-tags 1.0.9).

const jlng_message = 'lang attribute must have a valid value.'

// jlng_has: a list of the tables has the code.
fn jlng_has(codes string, code string) bool {
	return !code.contains_any(' :') && codes.contains(' ${code} ')
}

struct JlngSubtag {
	code string
	typ  int // the order of the type: language, extlang, script, region, variant
}

// jlng_subtags is Tag.prototype.subtags. A code in a place that is not its own has the type
// language.
fn jlng_subtags(codes []string) []JlngSubtag {
	mut out := []JlngSubtag{}
	for i, code in codes {
		if utf16_length_of(code) < 2 {
			break
		}
		typ := if i == 0 && jlng_has(jxt_languages, code) {
			0
		} else if code.len in [2, 3] && jlng_has(jxt_regions, code) {
			3
		} else if code.len == 3 && jlng_has(jxt_extlangs, code) {
			1
		} else if code.len in [2, 3] && code != 'aa' && jlng_has(jxt_languages, code) {
			// `aa` is the record 0 of the registry, which is taken for none.
			0
		} else if code.len >= 4 && jlng_has(jxt_variants, code) {
			4
		} else if code.len == 4 && jlng_has(jxt_scripts, code) {
			2
		} else {
			continue
		}
		out << JlngSubtag{
			code: code
			typ:  typ
		}
	}
	return out
}

// jlng_is_known: the index of the registry has the code; as every object of JavaScript, it has the
// two last ones too.
fn jlng_is_known(code string) bool {
	return jlng_has(jxt_languages, code) || jlng_has(jxt_extlangs, code)
		|| jlng_has(jxt_scripts, code) || jlng_has(jxt_regions, code)
		|| jlng_has(jxt_variants, code) || jlng_has(jxt_tags, code)
		|| jlng_has(jxt_deprecated_tags, code) || code in ['constructor', '__proto__']
}

// jlng_is_valid is Tag.prototype.valid.
fn jlng_is_valid(value string) bool {
	tag := jau_lower(js_trim(value))
	if jlng_has(jxt_tags, tag) || jlng_has(jxt_deprecated_tags, tag) {
		return jlng_has(jxt_tags, tag)
	}
	codes := tag.split('-')
	for i, code in codes {
		if utf16_length_of(code) < 2 {
			// After a singleton they only have a length.
			if codes[i..].any(utf16_length_of(it) > 8) {
				return false
			}
			break
		}
		if !jlng_is_known(code) {
			return false
		}
	}
	subtags := jlng_subtags(codes)
	if subtags.len == 0 || subtags[0].typ != 0 {
		return false
	}
	deprecated := [jxt_deprecated_languages, jxt_deprecated_extlangs, '', jxt_deprecated_regions,
		jxt_deprecated_variants]
	for i, subtag in subtags {
		if jlng_has(deprecated[subtag.typ], subtag.code) {
			return false
		}
		if i == 0 {
			continue
		}
		before := subtags[..i]
		// language-tags compares a variant with itself too: there is only one of each type.
		if before.any(it.typ == subtag.typ) {
			return false
		}
		if before.last().typ > subtag.typ {
			return false
		}
		if subtag.typ == 2
			&& jxt_suppressed_scripts.contains(' ${subtags[0].code}:${subtag.code} ') {
			return false
		}
	}
	return true
}

fn jlng_check(mut c Checker, mut r JxaRule, node int) ! {
	name := jau_prop_name(r.t, node)
	if name != '' && jau_upper(name) != 'LANG' {
		return
	}
	typ := c.jxa_type(mut r, r.t.nodes[node].parent)!
	if stv_to_boolean(typ) && !jau_is_string(typ, 'html') {
		return
	}
	value := c.jau_literal_prop_value(r.t, jau_attribute(r.t, node))!
	if value.kind == .null_ {
		return
	}
	if value.kind != .undefined_ && jlng_is_valid(jau_string(value) or { return jau_throws() }) {
		return
	}
	c.jxa_report(mut r, node, jlng_message)
}

fn (mut c Checker) lint_jsx_a11y_lang(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	return c.jxa_attributes(jsx_a11y_lang, root, abs_path, jlng_check, mut stats)
}
