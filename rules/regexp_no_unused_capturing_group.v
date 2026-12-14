module rules

import json2
import time

// Port of the `regexp/no-unused-capturing-group` rule of eslint-plugin-regexp 3.3.3 with its options
// (`fixable` and `allowNamed`), its fix and its suggestion: a capturing group that no backreference
// and no use of the regular expression reads.

const regexp_no_unused_capturing_group_messages = {
	'unusedCapturingGroup': 'Capturing group {{identifier}} is defined but never used.'
	'makeNonCapturing':     'Making this a non-capturing group.'
}

// rxucg_options are the options `fixable` and `allowNamed`.
fn rxucg_options(options []json2.Any) !(bool, bool) {
	o := option_object(regexp_no_unused_capturing_group, options, ['fixable', 'allowNamed'])!
	return o.bool_value('fixable')!, o.bool_value('allowNamed')!
}

// RxucgReferences are the indexes and the names that the uses of a regular expression read.
struct RxucgReferences {
mut:
	indexes          []f64
	group_names      []string
	has_unknown_name bool
	has_split        bool
}

// rxucg_references ports getCapturingGroupReferences of the rule; none when some use is not known.
fn rxucg_references(refs []RxCgRef) ?RxucgReferences {
	if refs.len == 0 {
		return none
	}
	mut out := RxucgReferences{}
	for ref in refs {
		match ref.typ {
			.unknown_usage, .unknown_ref {
				return none
			}
			.array_ref, .replacement_ref, .replacer_function_ref {
				if ref.kind == 'index' {
					if !ref.has_num {
						return none
					}
					out.indexes << ref.ref_num
				} else if ref.has_name && ref.ref_name != '' {
					out.group_names << ref.ref_name
				} else {
					out.has_unknown_name = true
				}
			}
			.split {
				out.has_split = true
			}
			else {}
		}
	}
	return out
}

fn (mut c Checker) lint_regexp_no_unused_capturing_group(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	fixable, allow_named := rxucg_options(c.rule_options(regexp_no_unused_capturing_group))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for re in c.rx_parsed_regexps(root, abs_path) {
		stats.checked++
		ast := &re.ast
		refs := rxucg_references(c.rx_capturing_group_references(root, t, abs_path, &re, true)) or { continue }
		groups := rx_capturing_groups(ast)
		mut unused := []int{}
		for index, group in groups {
			n := ast.nodes[group]
			if n.references.len > 0 || refs.has_split || f64(index + 1) in refs.indexes {
				continue
			}
			if n.has_name && (allow_named || refs.has_unknown_name || n.name in refs.group_names) {
				continue
			}
			unused << group
		}
		// Only the last groups can go: the others have the numbers of the ones after them.
		mut fixable_groups := []int{}
		for k := groups.len - 1; k >= 0 && groups[k] in unused; k-- {
			fixable_groups << groups[k]
		}
		for group in unused {
			n := ast.nodes[group]
			range := rx_node_range(ast, group)
			mut finding := c.rx_report(t, &re, range, 'unusedCapturingGroup', {
				'identifier': if n.has_name {
					"'${n.name}'"
				} else {
					'number ${groups.index(group) + 1}'
				}
			})
			if group in fixable_groups {
				raw := rx_raw(ast, group)
				text := '(?:' + if n.has_name { raw.all_after_first('>') } else { raw[1..] }
				fix := c.rx_fix_replace_node(t, &re, range, text)
				if fixable {
					finding = rx_with_fix(finding, fix)
				}
				if s := rx_suggestion('makeNonCapturing', {}, fix) {
					finding = Finding{
						...finding
						suggestions: [s]
					}
				}
			}
			findings << finding
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
