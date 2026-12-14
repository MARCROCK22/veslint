module rules

import time
import treesitter { Ident }

// Port of the `react/jsx-tag-spacing` rule of eslint-plugin-react 7.37.5: the spaces inside the brackets
// of a tag.

const rjts_messages = {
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

struct RjtsRule {
	f &ReaFile
mut:
	findings []Finding
}

// rjts_insert reports a space, or a line break, that is missing at an offset.
fn (mut r RjtsRule) rjts_insert(stmt Ident, message_id string, at int, text string) {
	r.findings << Finding{
		stmt:       stmt
		message_id: message_id
		has_fix:    true
		fix:        Fix{
			start: at
			end:   at
			text:  text
		}
	}
}

// rjts_remove reports the space between two offsets.
fn (mut r RjtsRule) rjts_remove(stmt Ident, message_id string, start int, end int) {
	r.findings << Finding{
		stmt:       stmt
		message_id: message_id
		has_fix:    true
		fix:        Fix{
			start: start
			end:   end
		}
	}
}

// rjts_closing_slash is validateClosingSlash, of the two last tokens of a tag or the two first ones.
fn (c &Checker) rjts_closing_slash(mut r RjtsRule, first SourceToken, second SourceToken, always bool, prefix string) {
	if r.f.tokens.is_space_between(first.end, second.start) == always {
		return
	}
	stmt := c.position_range(first.start, second.end)
	if always {
		r.rjts_insert(stmt, '${prefix}NeedSpace', second.start, ' ')
	} else {
		r.rjts_remove(stmt, '${prefix}NoSpace', first.end, second.start)
	}
}

// rjts_before_self_closing is validateBeforeSelfClosing.
fn (mut r RjtsRule) rjts_before_self_closing(node int, option string) {
	f := r.f
	left := f.t.nodes[rea_before_closing_bracket(f.t, node)].end
	slash := f.tokens.after(left, false) or { return }
	if rea_line_of(f.t, left) != rea_line_of(f.t, slash.start) {
		return
	}
	if option == 'proportional-always' && rea_is_multiline(f.t, node) {
		r.rjts_insert(rea_point(left), 'beforeSelfCloseNeedNewline', slash.start, '\n')
		return
	}
	spaced := f.tokens.is_space_between(left, slash.start)
	if option == 'never' {
		if spaced {
			previous := f.tokens.before(slash.start, false) or { return }
			r.rjts_remove(rea_point(slash.start), 'beforeSelfCloseNoSpace', previous.end, slash.start)
		}
	} else if !spaced {
		r.rjts_insert(rea_point(slash.start), 'beforeSelfCloseNeedSpace', slash.start, ' ')
	}
}

// rjts_after_opening is validateAfterOpening.
fn (c &Checker) rjts_after_opening(mut r RjtsRule, node int, option string) {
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
		r.rjts_remove(stmt, 'afterOpenNoSpace', bracket.end, name)
	} else {
		r.rjts_insert(stmt, 'afterOpenNeedSpace', name, ' ')
	}
}

// rjts_before_closing is validateBeforeClosing.
fn (c &Checker) rjts_before_closing(mut r RjtsRule, node int, option string) {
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
		r.rjts_insert(rea_point(left_end), 'beforeCloseNeedNewline', bracket.start, '\n')
		return
	}
	if rea_line_of(t, left_start) != rea_line_of(t, bracket.start) {
		return
	}
	spaced := f.tokens.is_space_between(left_end, bracket.start)
	stmt := c.position_range(left_end, bracket.start)
	if option == 'never' && spaced {
		r.rjts_remove(stmt, 'beforeCloseNoSpace', left_end, bracket.start)
	} else if (option == 'always' && !spaced) || (proportional
		&& t.typ(node) == .jsx_opening_element && spaced != rea_is_multiline(t, node)) {
		r.rjts_insert(stmt, 'beforeCloseNeedSpace', bracket.start, ' ')
	}
}

fn (mut c Checker) lint_react_jsx_tag_spacing(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	options := rea_options(c.rule_options(react_jsx_tag_spacing))
	closing_slash := rea_text_option(options, 'closingSlash', 'never')
	before_self_closing := rea_text_option(options, 'beforeSelfClosing', 'always')
	after_opening := rea_text_option(options, 'afterOpening', 'never')
	before_closing := rea_text_option(options, 'beforeClosing', 'allow')
	f := c.rea_file(root, abs_path) or { return [] }
	t := f.t
	sw := time.new_stopwatch()
	mut r := RjtsRule{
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
		if closing_slash != 'allow' && (closes || is_closing) {
			inside := f.tokens.inside(t.nodes[node].start, t.nodes[node].end, false)
			if is_closing {
				c.rjts_closing_slash(mut r, inside[0], inside[1], closing_slash == 'always',
					'closeSlash')
			} else {
				c.rjts_closing_slash(mut r, inside[inside.len - 2], inside[inside.len - 1],
					closing_slash == 'always', 'selfCloseSlash')
			}
		}
		if after_opening != 'allow' {
			c.rjts_after_opening(mut r, node, after_opening)
		}
		if before_self_closing != 'allow' && closes {
			r.rjts_before_self_closing(node, before_self_closing)
		}
		if before_closing != 'allow' && !closes {
			c.rjts_before_closing(mut r, node, before_closing)
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return r.findings
}
