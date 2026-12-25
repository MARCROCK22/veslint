module rules

import json2
import time
import treesitter { Ident }

// Port of the `@stylistic/jsx-tag-spacing` rule of @stylistic/eslint-plugin 6.1.1, with its options
// and its fixes: the spaces inside the brackets of a tag.

const sjts_messages = {
	'selfCloseSlashNoSpace':      'Whitespace is forbidden between `/` and `>`; write `/>`'
	'selfCloseSlashNeedSpace':    'Whitespace is required between `/` and `>`; write `/ >`'
	'closeSlashNoSpace':          'Whitespace is forbidden between `<` and `/`; write `</`'
	'closeSlashNeedSpace':        'Whitespace is required between `<` and `/`; write `< /`'
	'beforeSelfCloseNoSpace':     'A space is forbidden before closing bracket'
	'beforeSelfCloseNeedSpace':   'A space is required before closing bracket'
	'beforeSelfCloseNeedNewline': 'A newline is required before closing bracket'
	'afterOpenNoSpace':           'A space is forbidden after opening bracket'
	'afterOpenNeedSpace':         'A space is required after opening bracket'
	'beforeCloseNoSpace':         'A space is forbidden before closing bracket'
	'beforeCloseNeedSpace':       'Whitespace is required before closing bracket'
	'beforeCloseNeedNewline':     'A newline is required before closing bracket'
}

struct SjtsOptions {
	closing_slash       string
	before_self_closing string
	after_opening       string
	before_closing      string
}

fn sjts_options(options []json2.Any) !SjtsOptions {
	given := sty_option_object(options, 0)
	return SjtsOptions{
		closing_slash:       rea_text_option(given, 'closingSlash', 'never')
		before_self_closing: rea_text_option(given, 'beforeSelfClosing', 'always')
		after_opening:       rea_text_option(given, 'afterOpening', 'never')
		before_closing:      rea_text_option(given, 'beforeClosing', 'allow')
	}
}

struct SjtsRule {
	f &SjxFile
mut:
	findings []Finding
}

// sjts_insert reports a space, or a line break, that is missing at an offset.
fn (mut r SjtsRule) sjts_insert(stmt Ident, message_id string, at int, text string) {
	r.findings << Finding{
		stmt:       stmt
		message_id: message_id
		has_fix:    true
		fix:        fix_replace_range(at, at, text)
	}
}

// sjts_remove reports the space between two offsets.
fn (mut r SjtsRule) sjts_remove(stmt Ident, message_id string, start int, end int) {
	r.findings << Finding{
		stmt:       stmt
		message_id: message_id
		has_fix:    true
		fix:        fix_replace_range(start, end, '')
	}
}

// sjts_closing_slash is validateClosingSlash, of the two last tokens of a tag or the two first ones.
fn (c &Checker) sjts_closing_slash(mut r SjtsRule, first SourceToken, second SourceToken, always bool, prefix string) {
	if r.f.tokens.is_space_between(first.end, second.start) == always {
		return
	}
	stmt := c.position_range(first.start, second.end)
	if always {
		r.sjts_insert(stmt, '${prefix}NeedSpace', second.start, ' ')
	} else {
		r.sjts_remove(stmt, '${prefix}NoSpace', first.end, second.start)
	}
}

// sjts_before_self_closing is validateBeforeSelfClosing.
fn (mut r SjtsRule) sjts_before_self_closing(node int, option string) {
	f := r.f
	left := f.t.nodes[rea_before_closing_bracket(f.t, node)].end
	slash := f.tokens.after(left, false) or { return }
	if rea_line_of(f.t, left) != rea_line_of(f.t, slash.start) {
		return
	}
	if option == 'proportional-always' && rea_is_multiline(f.t, node) {
		r.sjts_insert(rea_point(left), 'beforeSelfCloseNeedNewline', slash.start, '\n')
		return
	}
	spaced := f.tokens.is_space_between(left, slash.start)
	if option == 'never' {
		if spaced {
			previous := f.tokens.before(slash.start, false) or { return }
			r.sjts_remove(rea_point(slash.start), 'beforeSelfCloseNoSpace', previous.end, slash.start)
		}
	} else if !spaced {
		r.sjts_insert(rea_point(slash.start), 'beforeSelfCloseNeedSpace', slash.start, ' ')
	}
}

// sjts_after_opening is validateAfterOpening.
fn (c &Checker) sjts_after_opening(mut r SjtsRule, node int, option string) {
	f := r.f
	name := f.t.nodes[rh_child(f.t, node, .name)].start
	bracket := f.tokens.before(name, false) or { return }
	if option == 'allow-multiline' && rea_line_of(f.t, bracket.start) != rea_line_of(f.t, name) {
		return
	}
	spaced := f.tokens.is_space_between(bracket.end, name)
	if spaced == (option == 'always') {
		return
	}
	stmt := c.position_range(bracket.start, name)
	if spaced {
		r.sjts_remove(stmt, 'afterOpenNoSpace', bracket.end, name)
	} else {
		r.sjts_insert(stmt, 'afterOpenNeedSpace', name, ' ')
	}
}

// sjts_before_closing is validateBeforeClosing.
fn (c &Checker) sjts_before_closing(mut r SjtsRule, node int, option string) {
	f := r.f
	t := f.t
	proportional := option == 'proportional-always'
	mut left_start := 0
	mut left_end := 0
	if proportional {
		left := rea_before_closing_bracket(t, node)
		left_start = t.nodes[left].start
		left_end = t.nodes[left].end
	} else {
		left := f.tokens.before(t.nodes[node].end - 1, false) or { return }
		left_start = left.start
		left_end = left.end
	}
	bracket := f.tokens.after(left_end, false) or { return }
	if proportional && rea_is_multiline(t, node)
		&& rea_line_of(t, left_end) == rea_line_of(t, bracket.start) {
		r.sjts_insert(rea_point(left_end), 'beforeCloseNeedNewline', bracket.start, '\n')
		return
	}
	if rea_line_of(t, left_start) != rea_line_of(t, bracket.start) {
		return
	}
	spaced := f.tokens.is_space_between(left_end, bracket.start)
	stmt := c.position_range(left_end, bracket.start)
	if option == 'never' && spaced {
		r.sjts_remove(stmt, 'beforeCloseNoSpace', left_end, bracket.start)
	} else if (option == 'always' && !spaced) || (proportional
		&& t.typ(node) == .jsx_opening_element && spaced != rea_is_multiline(t, node)) {
		r.sjts_insert(stmt, 'beforeCloseNeedSpace', bracket.start, ' ')
	}
}

// sjts_loses_name tells whether ESLint throws on a closing tag: in `<//* a */b>` typescript-estree
// has a line comment after the `<`, with the name in it, and isSpaceBetween, which looks for the name
// from there, finds the end of the file unless there is something in the lines below.
fn (f &SjxFile) sjts_loses_name(closing int) bool {
	t := f.t
	line := rea_start_line(t, closing)
	if t.src[f.start(closing) + 2] != `/`
		|| rea_start_line(t, rh_child(t, closing, .name)) != line {
		return false
	}
	if line >= t.line_starts.len {
		return true
	}
	f.tokens.after(t.line_starts[line], true) or { return true }
	return false
}

fn (mut c Checker) lint_stylistic_jsx_tag_spacing(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	options := sjts_options(c.rule_options(stylistic_jsx_tag_spacing))!
	f := c.sjx_file(root, abs_path) or { return [] }
	t := f.t
	sw := time.new_stopwatch()
	mut r := SjtsRule{
		f: f
	}
	for step in t.steps() {
		node := step.node
		if step.leave || t.typ(node) !in [.jsx_opening_element, .jsx_closing_element] {
			continue
		}
		stats.checked++
		closes := t.flag(node, .self_closing) or { false }
		is_closing := t.typ(node) == .jsx_closing_element
		slash := options.closing_slash
		if is_closing && (slash != 'allow' || options.after_opening != 'allow')
			&& f.sjts_loses_name(node) {
			return []
		}
		inside := f.tokens.inside(f.start(node), f.end(node), false)
		if closes && slash != 'allow' {
			c.sjts_closing_slash(mut r, inside[inside.len - 2], inside[inside.len - 1],
				slash == 'always', 'selfCloseSlash')
		}
		if options.after_opening != 'allow' {
			c.sjts_after_opening(mut r, node, options.after_opening)
		}
		if is_closing && slash != 'allow' {
			c.sjts_closing_slash(mut r, inside[0], inside[1], slash == 'always', 'closeSlash')
		}
		if closes && options.before_self_closing != 'allow' {
			r.sjts_before_self_closing(node, options.before_self_closing)
		}
		if !closes && options.before_closing != 'allow' {
			c.sjts_before_closing(mut r, node, options.before_closing)
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return r.findings
}
