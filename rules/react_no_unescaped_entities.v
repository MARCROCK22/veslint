module rules

import estree
import json2
import time

// Port of the `react/no-unescaped-entities` rule of eslint-plugin-react 7.37.5: some characters are
// not written as such in the text of an element.

const rnue_messages = {
	'unescapedEntity':     'HTML entity, `{{entity}}` , must be escaped.'
	'unescapedEntityAlts': '`{{entity}}` can be escaped with {{alts}}.'
	'replaceWithAlt':      'Replace with `{{alt}}`.'
}

struct RnueEntity {
	text         string
	is_text      bool // the option gives only the character
	has_alts     bool
	alternatives []string
}

const rnue_defaults = [
	RnueEntity{
		text:         '>'
		has_alts:     true
		alternatives: ['&gt;']
	},
	RnueEntity{
		text:         '"'
		has_alts:     true
		alternatives: ['&quot;', '&ldquo;', '&#34;', '&rdquo;']
	},
	RnueEntity{
		text:         "'"
		has_alts:     true
		alternatives: ['&apos;', '&lsquo;', '&#39;', '&rsquo;']
	},
	RnueEntity{
		text:         '}'
		has_alts:     true
		alternatives: ['&#125;']
	},
]

fn rnue_options(options []json2.Any) []RnueEntity {
	forbid := rea_options(options)['forbid'] or { return rnue_defaults }
	mut out := []RnueEntity{}
	for item in forbid.as_array() {
		if item is string {
			out << RnueEntity{
				text:    item
				is_text: true
			}
		} else {
			entry := item.as_map()
			out << RnueEntity{
				text:         rea_json_string(entry['char'] or { json2.Any('') })
				has_alts:     'alternatives' in entry
				alternatives: jau_json_strings(entry['alternatives'] or { json2.Any('') })
			}
		}
	}
	// Each character of the text is compared with the option: only one of a UTF-16 unit is equal.
	return out.filter(it.text != '' && it.text.runes().len == 1 && it.text.runes()[0] <= 0xffff)
}

fn (mut c Checker) lint_react_no_unescaped_entities(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	entities := rnue_options(c.rule_options(react_no_unescaped_entities))
	t := c.es_tree(root, abs_path) or { return [] }
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	for step in t.steps() {
		node := step.node
		if step.leave || !rea_is_text(t, node) || !rea_is_jsx(t, t.nodes[node].parent) {
			continue
		}
		stats.checked++
		if t.text_lines.len > 0 {
			findings << rnue_shifted(t, node, entities) or { return [] }
			continue
		}
		text := rh_text(t, node)
		if !entities.any(text.contains(it.text)) {
			continue
		}
		first := rea_start_line(t, node)
		last := rea_end_line(t, node)
		for line in first .. last + 1 {
			start := if line == first { t.nodes[node].start } else { t.line_starts[line - 1] }
			end := if line == last {
				t.nodes[node].end
			} else {
				t.line_starts[line - 1] + rea_line_text(t, line).len
			}
			for entity in entities {
				mut at := start
				for {
					at = t.src.index_after(entity.text, at) or { break }
					if at >= end {
						break
					}
					if !entity.is_text && !entity.has_alts {
						// ESLint throws: there are no alternatives.
						return []
					}
					mut suggestions := []Suggestion{}
					for alternative in entity.alternatives {
						// The lines of the text are those that end at LF: where the file has another
						// line break, ESLint counts them otherwise.
						mut lines := text.split('\n')
						index := line - first
						if index < lines.len {
							lines[index] = rnue_replace(lines[index], t.src[start..at], entity.text,
								alternative)
						}
						suggestions << Suggestion{
							message_id: 'replaceWithAlt'
							data:       {
								'alt': alternative
							}
							fix:        Fix{
								start: t.nodes[node].start
								end:   t.nodes[node].end
								text:  lines.join('\n')
							}
						}
					}
					findings << Finding{
						stmt:        rea_point(at)
						message_id:  if entity.is_text {
							'unescapedEntity'
						} else {
							'unescapedEntityAlts'
						}
						data:        {
							'entity': entity.text
							'alts':   entity.alternatives.map('`${it}`').join(', ')
						}
						suggestions: suggestions
					}
					at += entity.text.len
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// rnue_shifted are the reports on a text of a .vue file where the lines of `sourceCode.lines` are not those
// of the locations (EsTree.text_lines): the lines the rule reads are other ones, and so are the characters
// it finds. None where ESLint throws: an entity without alternatives.
fn rnue_shifted(t &estree.EsTree, node int, entities []RnueEntity) ?[]Finding {
	mut findings := []Finding{}
	first, first_column := t.line_column(t.nodes[node].start)
	last, last_column := t.line_column(t.nodes[node].end)
	raw := rh_text(t, node).split('\n')
	for line in first .. last + 1 {
		mut units := utf16_units(rea_line_text(t, line))
		if line == last && last_column < units.len {
			units = units[..last_column].clone()
		}
		start := if line == first { first_column } else { 0 }
		for entity in entities {
			unit := utf16_units(entity.text)[0]
			for at := start; at < units.len; at++ {
				if units[at] != unit {
					continue
				}
				if !entity.is_text && !entity.has_alts {
					return none
				}
				mut suggestions := []Suggestion{}
				for alternative in entity.alternatives {
					mut lines := raw.clone()
					if line - first < lines.len {
						lines[line - first] = rnue_replace_unit(lines[line - first], at - start,
							alternative)
					}
					suggestions << Suggestion{
						message_id: 'replaceWithAlt'
						data:       {
							'alt': alternative
						}
						fix:        Fix{
							start: t.nodes[node].start
							end:   t.nodes[node].end
							text:  lines.join('\n')
						}
					}
				}
				findings << Finding{
					stmt:             rea_point(t.nodes[node].start)
					message_id:       if entity.is_text {
						'unescapedEntity'
					} else {
						'unescapedEntityAlts'
					}
					data:             {
						'entity': entity.text
						'alts':   entity.alternatives.map('`${it}`').join(', ')
					}
					suggestions:      suggestions
					line_loc:         true
					fixed_line:       line
					fixed_column:     at + 1
					fixed_end_line:   line
					fixed_end_column: at + 1
				}
			}
		}
	}
	return findings
}

// rnue_replace replaces the character of a line that comes after as many UTF-16 units as `before`
// has, which are these but when ESLint's lines are others.
fn rnue_replace(line string, before string, entity string, alternative string) string {
	if line.starts_with(before + entity) {
		return before + alternative + line[before.len + entity.len..]
	}
	return rnue_replace_unit(line, utf16_units(before).len, alternative)
}

// rnue_replace_unit is `line.slice(0, index) + alternative + line.slice(index + 1)`.
fn rnue_replace_unit(line string, index int, alternative string) string {
	units := utf16_units(line)
	if index >= units.len {
		return line + alternative
	}
	return utf16_to_string(units[..index]) + alternative + utf16_to_string(units[index + 1..])
}
