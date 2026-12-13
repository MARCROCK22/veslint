module rules

import estree
import regexpp
import time

// Port of the `regexp/strict` rule of eslint-plugin-regexp 3.3.3 (it has no options), with its fixes and
// its suggestion: what the syntax of Annex B allows and the strict one (the one of the `u` flag) does
// not, in a pattern without the `u` and `v` flags; whatever else the strict syntax rejects is reported
// with the message of regexpp's validator (strict, ES2020).

const regexp_strict_messages = {
	'invalidControlEscape':     'Invalid or incomplete control escape sequence. Either use a valid control escape sequence or escaping the standalone backslash.'
	'incompleteEscapeSequence': 'Incomplete escape sequence {{expr}}. Either use a valid escape sequence or remove the useless escaping.'
	'invalidPropertyEscape':    'Invalid property escape sequence {{expr}}. Either use a valid property escape sequence or remove the useless escaping.'
	'incompleteBackreference':  'Incomplete backreference {{expr}}. Either use a valid backreference or remove the useless escaping.'
	'unescapedSourceCharacter': 'Unescaped source character {{expr}}.'
	'octalEscape':              'Invalid legacy octal escape sequence {{expr}}. Use a hexadecimal escape instead.'
	'uselessEscape':            'Useless identity escapes with non-syntax characters are forbidden.'
	'invalidRange':             'Invalid character class range. A character set cannot be the minimum or maximum of a character class range. Either escape the `-` or fix the character class range.'
	'quantifiedAssertion':      'Assertion are not allowed to be quantified directly.'
	'regexMessage':             '{{message}}.'
	'hexEscapeSuggestion':      'Replace the octal escape with a hexadecimal escape.'
}

fn (mut c Checker) lint_regexp_strict(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	regexps := c.rx_regexps(root, abs_path)
	t := c.es_tree(root, abs_path) or { return findings }
	for re in regexps {
		if re.kind !in [.literal, .source] {
			continue
		}
		stats.checked++
		ast := &re.ast
		if re.flags.unicode || re.flags.unicode_sets {
			// These flags make the syntax strict.
			continue
		}
		mut reported := false
		mut named_backreference := false
		for event in ast.visit_events() {
			if !event.enter {
				continue
			}
			n := ast.nodes[event.node]
			if n.kind == .backreference && n.ref_is_name {
				named_backreference = true
			}
			if f := c.rxst_check(t, &re, event.node) {
				findings << f
				reported = true
			}
		}
		// The rule leaves out the patterns with named backreferences (a bug of regexpp).
		if reported || named_backreference {
			continue
		}
		regexpp.validate_pattern(re.source.value, 0, re.source.value.len, regexpp.PatternFlags{},
			ecma_version: 2020
			strict:       true
		) or {
			findings << Finding{
				stmt:       c.es_tree_position(t, re.node)
				message_id: 'regexMessage'
				data:       {
					'message': err.msg()
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// rxst_check ports the handlers of the visitor: the report of a node of the pattern, if any.
fn (c &Checker) rxst_check(t &estree.EsTree, re &RxRegExp, node int) ?Finding {
	ast := &re.ast
	n := ast.nodes[node]
	if n.kind == .quantifier && ast.nodes[n.element].kind == .assertion {
		// \b+
		rest := rx_slice(ast, node, ast.nodes[n.element].end - n.start, n.end - n.start)
		return c.rxst_report(t, re, node, 'quantifiedAssertion', '(?:${rx_raw(ast, n.element)})${rest}')
	}
	if n.kind == .character_class {
		for i, element in n.elements {
			if ast.nodes[element].kind != .character_set {
				continue
			}
			// [\w-a] and [a-\w]
			if (i + 2 < n.elements.len && rx_raw(ast, n.elements[i + 1]) == '-')
				|| (i >= 2 && rx_raw(ast, n.elements[i - 1]) == '-'
					&& ast.nodes[n.elements[i - 2]].kind != .character_class_range) {
				return c.rxst_report(t, re, element, 'invalidRange', '')
			}
		}
		return none
	}
	if n.kind != .character {
		return none
	}
	raw := rx_raw(ast, node)
	match raw {
		'\\' {
			return c.rxst_report(t, re, node, 'invalidControlEscape', '')
		}
		'\\u', '\\x' {
			return c.rxst_report(t, re, node, 'incompleteEscapeSequence', '')
		}
		'\\p', '\\P' {
			return c.rxst_report(t, re, node, 'invalidPropertyEscape', '')
		}
		else {}
	}
	if n.value != 0 && rx_is_octal_escape(raw) {
		// It might be meant as a backreference: a suggestion and not a fix.
		finding := c.rxst_report(t, re, node, 'octalEscape', '')
		hex := n.value.hex()
		suggestion := rx_suggestion('hexEscapeSuggestion', {}, c.rx_fix_replace_node(t, re,
			rx_node_range(ast, node), '\\x${if hex.len < 2 { '0' } else { '' }}${hex}')) or {
			return finding
		}
		return Finding{
			...finding
			suggestions: [suggestion]
		}
	}
	in_class := ast.nodes[n.parent].kind in [.character_class, .character_class_range]
	if !in_class {
		if raw == '\\k' {
			return c.rxst_report(t, re, node, 'incompleteBackreference', '')
		}
		if raw in ['{', '}', ']'] {
			return c.rxst_report(t, re, node, 'unescapedSourceCharacter', '\\${raw}')
		}
	}
	if raw.len < 2 || raw[0] != `\\` || rx_is_escape_sequence(raw) {
		return none
	}
	identity := raw[1..]
	syntax_characters := if in_class { '\\/()[]{}^$.|-+*?' } else { '\\/()[]{}^$.|+*?' }
	if n.value == int(ast.source[n.start + 1]) && !syntax_characters.contains(identity) {
		// \g
		return c.rxst_report(t, re, node, 'uselessEscape', identity)
	}
	return none
}

// rxst_report ports `report`: a report at the node, fixed with the text when there is one.
fn (c &Checker) rxst_report(t &estree.EsTree, re &RxRegExp, node int, message_id string, text string) Finding {
	range := rx_node_range(&re.ast, node)
	finding := c.rx_report(t, re, range, message_id, {
		'expr': rx_mention_node(&re.ast, node)
	})
	if text == '' {
		return finding
	}
	return rx_with_fix(finding, c.rx_fix_replace_node(t, re, range, text))
}
