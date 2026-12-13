module rules

import json2
import time

// Port of the `regexp/prefer-named-replacement` rule of eslint-plugin-regexp 3.3.3 with its option
// (strictTypes, true by default) and its fix: a `$n` of the replacement string literal of `replace` or
// `replaceAll` that refers to a named capturing group.

const regexp_prefer_named_replacement_messages = {
	'unexpected': 'Unexpected indexed reference in replacement string.'
}

// rx_strict_types is the option strictTypes of prefer-named-replacement and
// prefer-result-array-groups (true when missing or null).
fn rx_strict_types(rule string, options []json2.Any) !bool {
	o := option_object(rule, options, ['strictTypes'])!
	value := o.values['strictTypes'] or { return true }
	if value is json2.Null {
		return true
	}
	return o.bool_value('strictTypes')!
}

// rxpnr_options is strictTypes.
fn rxpnr_options(options []json2.Any) !bool {
	return rx_strict_types(regexp_prefer_named_replacement, options)!
}

fn (mut c Checker) lint_regexp_prefer_named_replacement(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	strict_types := rxpnr_options(c.rule_options(regexp_prefer_named_replacement))!
	mut findings := []Finding{}
	regexps := c.rx_regexps(root, abs_path)
	t := c.es_tree(root, abs_path) or { return findings }
	for re in regexps {
		if re.kind !in [.literal, .source] {
			continue
		}
		stats.checked++
		ast := &re.ast
		groups := rx_capturing_groups(ast)
		if groups.len == 0 {
			continue
		}
		for ref in c.rx_capturing_group_references(root, t, abs_path, &re, strict_types) {
			if ref.typ != .replacement_ref || ref.kind != 'index' || !ref.has_range {
				continue
			}
			// The group by its number; none for a number that is not the one of a group.
			index := int(ref.ref_num) - 1
			if f64(index + 1) != ref.ref_num || index < 0 || index >= groups.len {
				continue
			}
			name := ast.nodes[groups[index]].name
			if name == '' {
				continue
			}
			findings << Finding{
				stmt:       c.position_range(ref.start, ref.end)
				message_id: 'unexpected'
				text_loc:   true
				has_fix:    true
				fix:        fix_replace_range(ref.start, ref.end, '\$<${name}>')
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
