module jsregexp

// JsRegex is `new RegExp(pattern, flags)` with flags among `imsuv` (esquery's selectors allow all but
// `v`): with `u` or `v` the pattern is read in that mode over the code points of the text, and
// without them with the syntax of Annex B over the UTF-16 units. The flags `i`, `m` and `s` are
// those the parsers already know for modifiers (`(?ims:…)`), in effect from the start.
pub struct JsRegex {
	prog RegexpProgram
pub:
	unicode bool
}

// js_regex_new ports `new RegExp(pattern, flags)`: an error when V8 throws (also for a repeated
// flag), or when the matcher does not support the pattern. The flags `d`, `g` and `y` change
// nothing here: what they do is up to the caller.
pub fn js_regex_new(pattern string, flags string) !JsRegex {
	units := units_of_string(pattern)
	regexp_new(units, flags) or { return error('Invalid regular expression: /${pattern}/${flags}') }
	icase := flags.contains('i')
	multiline := flags.contains('m')
	dot_all := flags.contains('s')
	if flags.contains('u') || flags.contains('v') {
		src := regexp_chars(units, .unicode)
		mut p := RxParser{
			src:              src
			names:            rx_group_names(src)
			icase:            icase
			multiline:        multiline
			dot_all:          dot_all
			last_group_icase: icase
			sets:             flags.contains('v')
		}
		root := p.disjunction()!
		return JsRegex{
			unicode: true
			prog:    rx_program(root, p.group)!
		}
	}
	src := units.map(u32(it))
	mut p := RxLegacyParser{
		src:       src
		names:     rx_group_names(src)
		captures:  rx_count_captures(src)
		icase:     icase
		multiline: multiline
		dot_all:   dot_all
	}
	root := p.disjunction()!
	return JsRegex{
		unicode: false
		prog:    rx_program(root, p.group)!
	}
}

// test ports `regexp.test(text)` on the UTF-16 units of the text (a lone surrogate is a unit of
// its own, and a code point of its own in the `u` and `v` modes); an error when the search takes too long.
pub fn (r &JsRegex) test(units []u16) !bool {
	if r.unicode {
		found, _, _, _ := regexp_exec(r.prog, utf16_code_points(units).map(rune(it)), 0)!
		return found
	}
	return regexp_test_annex_b(r.prog, units)
}

// exec ports `regexp.exec(text)` from `from` (a `lastIndex`) for a regular expression without the
// `g` and `y` flags: whether there is a match, its start and end, and the capture slots (2 per
// group, group 0 unused, -1 when the group did not take part). The indexes are of the UTF-16 units
// of the text, and of its code points in the `u` and `v` modes (`unicode`). An error when the search takes too long.
pub fn (r &JsRegex) exec(units []u16, from int) !(bool, int, int, []int) {
	if r.unicode {
		return regexp_exec(r.prog, utf16_code_points(units).map(rune(it)), from)
	}
	return regexp_exec(r.prog, units.map(rune(it)), from)
}

// rx_program compiles the tree of a parsed pattern with `groups` capturing groups.
fn rx_program(root RxNode, groups int) !RegexpProgram {
	mut c := RxCompiler{
		slots: 2 * (groups + 1)
	}
	c.emit(root, false)!
	c.insts << RxInst{
		op: .match_
	}
	return RegexpProgram{
		insts:  c.insts
		groups: groups
		slots:  c.slots
	}
}
