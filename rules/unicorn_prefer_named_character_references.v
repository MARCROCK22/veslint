module rules

import json2
import time

// Port of the `unicorn/prefer-named-character-references` rule of eslint-plugin-unicorn 81.0.2, with its
// option, its fix and its suggestion, for JSX and, with `checkStrings`, JavaScript strings and templates
// (its CSS, HTML, JSON, Markdown, SOML, TOML and YAML handlers are for other languages).

const untxnc_messages = {
	'prefer-named-character-references': 'Prefer `{{replacement}}` over `{{reference}}`.'
	'replace':                           'Replace `{{reference}}` with `{{replacement}}`.'
}

fn untxnc_options(options []json2.Any) !bool {
	o := option_object(unicorn_prefer_named_character_references, options, ['checkStrings'])!
	return o.bool_value('checkStrings')!
}

// untxnc_name is the name of the code point in one of the tables of unicorn_text_entities.v.
fn untxnc_name(codes []u32, names string, code u32) ?string {
	mut low := 0
	mut high := codes.len
	for low < high {
		middle := (low + high) / 2
		if codes[middle] < code {
			low = middle + 1
		} else {
			high = middle
		}
	}
	if low == codes.len || codes[low] != code {
		return none
	}
	return names.split(' ')[low]
}

// UntxncReference is a numeric reference of the text, with the named one that replaces it.
struct UntxncReference {
	start       int
	end         int
	replacement string
}

// untxnc_jsx_references are the references of a JSX text or attribute (getJsxReplacement).
fn untxnc_jsx_references(text string) []UntxncReference {
	mut out := []UntxncReference{}
	for reference in unc_numeric_character_references(text) {
		name := untxnc_name(untext_jsx_codes, untext_jsx_names, u32(reference.code_point)) or {
			continue
		}
		out << UntxncReference{
			start:       reference.start
			end:         reference.end
			replacement: '&${name};'
		}
	}
	return out
}

// untxnc_html_references are the references of a text of HTML (completeReferencePattern, which needs the
// semicolon, and getHtmlReplacement: encodeHTML(decodeHTML(reference)) when it is a name).
fn untxnc_html_references(text string) []UntxncReference {
	mut out := []UntxncReference{}
	mut i := 0
	for {
		i = text.index_after('&#', i) or { break }
		length, character := html_numeric_reference(text, i + 1)
		end := i + 1 + length
		if length == 0 || text[end - 1] != `;` {
			i += 2
			continue
		}
		code := u32(character.runes()[0])
		if name := untxnc_name(untext_html_codes, untext_html_names, code) {
			out << UntxncReference{
				start:       i
				end:         end
				replacement: '&${name};'
			}
		}
		i = end
	}
	return out
}

fn (c &Checker) untxnc_findings(start int, text string, references []UntxncReference, suggest bool) []Finding {
	mut out := []Finding{}
	for reference in references {
		data := {
			'reference':   text[reference.start..reference.end]
			'replacement': reference.replacement
		}
		from := start + reference.start
		to := start + reference.end
		fix := fix_replace_range(from, to, reference.replacement)
		out << Finding{
			stmt:        c.position_range(from, to)
			message_id:  'prefer-named-character-references'
			data:        data
			text_loc:    true
			has_fix:     !suggest
			fix:         if suggest { Fix{} } else { fix }
			suggestions: if suggest {
				[
					Suggestion{
						message_id: 'replace'
						data:       data
						fix:        fix
					},
				]
			} else {
				[]Suggestion{}
			}
		}
	}
	return out
}

fn (mut c Checker) lint_unicorn_prefer_named_character_references(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	check_strings := untxnc_options(c.rule_options(unicorn_prefer_named_character_references))!
	if !c.src.contains('&#') {
		return findings
	}
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		match t.typ(node) {
			.jsx_text {
				stats.checked++
				text := c.un_text(t, node)
				findings << c.untxnc_findings(t.nodes[node].start, text, untxnc_jsx_references(text),
					false)
			}
			.jsx_attribute {
				stats.checked++
				value := t.node(node, .value) or { continue }
				if un_is_string_literal(t, value) {
					text := c.un_text(t, value)
					findings << c.untxnc_findings(t.nodes[value].start, text, untxnc_jsx_references(text),
						false)
				}
			}
			.literal {
				if !check_strings || !un_is_string_literal(t, node) || upsr_restricted(t, node) {
					continue
				}
				stats.checked++
				text := c.un_text(t, node)
				findings << c.untxnc_findings(t.nodes[node].start, text, untxnc_html_references(text),
					true)
			}
			.template_literal {
				if !check_strings || upsr_restricted(t, node) {
					continue
				}
				stats.checked++
				for quasi in t.list(node, .quasis) or { []int{} } {
					text := c.un_text(t, quasi)
					findings << c.untxnc_findings(t.nodes[quasi].start, text, untxnc_html_references(text),
						true)
				}
			}
			else {}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
