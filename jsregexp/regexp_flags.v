module jsregexp

// JsRegex is `new RegExp(pattern, flags)` with flags among `imsuv` (esquery's selectors allow all but
// `v`): with `u` or `v` the pattern is read in that mode over the code points of the text, and
// without them with the syntax of Annex B over the UTF-16 units. The flags `i`, `m` and `s` are
// those the parsers already know for modifiers (`(?ims:…)`), in effect from the start.
pub struct JsRegex {
	prog RegexpProgram
pub:
	unicode bool
	names   []JsRegexGroup // the named groups, in the order of the pattern
}

// JsRegexGroup is a name with its capturing groups (several in different alternatives).
pub struct JsRegexGroup {
pub:
	name    string
	indexes []int
}

// js_regex_new ports `new RegExp(pattern, flags)`: an error when V8 throws (also for a repeated
// flag). The flags `d`, `g` and `y` change nothing here: what they do is up to the caller.
pub fn js_regex_new(pattern string, flags string) !JsRegex {
	value := regexp_new(utf16_units(pattern), flags) or {
		return error('Invalid regular expression: /${pattern}/${flags}')
	}
	return js_regex_of(value)
}

// js_regex_of is the regular expression to search with of a RegExp.
pub fn js_regex_of(value RegexpValue) !JsRegex {
	flags := value.flags
	icase := flags.contains('i')
	multiline := flags.contains('m')
	dot_all := flags.contains('s')
	unicode := flags.contains('u') || flags.contains('v')
	src := if unicode {
		regexp_chars(value.pattern, .unicode)
	} else {
		value.pattern.map(u32(it))
	}
	names := rx_group_names(src)
	mut root := RxNode{}
	mut groups := 0
	if unicode {
		mut p := RxParser{
			src:              src
			names:            names
			icase:            icase
			multiline:        multiline
			dot_all:          dot_all
			last_group_icase: icase
			sets:             flags.contains('v')
		}
		root = p.disjunction()!
		groups = p.group
	} else {
		mut p := RxLegacyParser{
			src:       src
			names:     names
			captures:  rx_count_captures(src)
			icase:     icase
			multiline: multiline
			dot_all:   dot_all
		}
		root = p.disjunction()!
		groups = p.group
	}
	mut named := []JsRegexGroup{}
	for name, indexes in names {
		named << JsRegexGroup{name, indexes}
	}
	return JsRegex{
		unicode: unicode
		prog:    rx_program(root, groups)!
		names:   named
	}
}

// points is a text as the regular expression reads it (see exec_points).
fn (r &JsRegex) points(units []u16) []u32 {
	return if r.unicode { utf16_code_points(units) } else { units.map(u32(it)) }
}

// test ports `regexp.test(text)` on the UTF-16 units of the text (a lone surrogate is a unit of
// its own, and a code point of its own in the `u` and `v` modes); an error when the search takes too long.
pub fn (r &JsRegex) test(units []u16) !bool {
	found, _, _ := r.exec_points(r.points(units), 0)!
	return found
}

// exec ports `regexp.exec(text)` from `from` (a `lastIndex`) for a regular expression without the
// `g` and `y` flags: whether there is a match, its start and end, and the capture slots (2 per
// group, group 0 unused, -1 when the group did not take part). The indexes are of the UTF-16 units
// of the text, and of its code points in the `u` and `v` modes (`unicode`). An error when the search takes too long.
pub fn (r &JsRegex) exec(units []u16, from int) !(bool, int, int, []int) {
	return rx_exec(r.prog, r.points(units), from)
}

// rx_program compiles the tree of a parsed pattern with `groups` capturing groups.
fn rx_program(root RxNode, groups int) !RegexpProgram {
	mut c := RxCompiler{
		slots: 2 * (groups + 1)
	}
	rx_referenced(root, mut c.referenced)
	c.emit(root, false)!
	c.insts << RxInst{
		op: .match_
	}
	return RegexpProgram{
		insts:      c.insts
		groups:     groups
		slots:      c.slots
		states:     c.states
		referenced: c.referenced
	}
}
