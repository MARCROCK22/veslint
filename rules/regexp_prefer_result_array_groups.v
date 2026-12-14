module rules

import estree
import json2
import time
import tsgo { TypeResponse }

// Port of the `regexp/prefer-result-array-groups` rule of eslint-plugin-regexp 3.3.3 with its option
// (strictTypes, true by default) and its fix: the result of a named capturing group read by its index
// (`match[1]`) instead of by its name (`match.groups.name`, with `groups!` where TypeScript's type of
// the array is RegExpMatchArray or RegExpExecArray; no fix where the type is another one).

const regexp_prefer_result_array_groups_messages = {
	'unexpected': "Unexpected indexed access for the named capturing group '{{ name }}' from regexp result array."
}

// rxprag_options is strictTypes.
fn rxprag_options(options []json2.Any) !bool {
	return rx_strict_types(regexp_prefer_result_array_groups, options)!
}

fn (mut c Checker) lint_regexp_prefer_result_array_groups(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	strict_types := rxprag_options(c.rule_options(regexp_prefer_result_array_groups))!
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
			if ref.typ != .array_ref || ref.kind != 'index' || !ref.has_num {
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
			mut finding := Finding{
				stmt:       c.es_tree_position(t, ref.prop.node)
				message_id: 'unexpected'
				data:       {
					'name': name
				}
			}
			if ref.prop.kind == .member && (t.flag(ref.prop.node, .computed) or { false }) {
				finding = rx_with_fix(finding, c.rxprag_fix(t, abs_path, ref.prop.node, name))
			}
			findings << finding
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// rxprag_fix is the fix of a computed member expression: from its `[` to its end.
fn (mut c Checker) rxprag_fix(t &estree.EsTree, abs_path string, member int, name string) ?Fix {
	object := t.node(member, .object)?
	property := t.node(member, .property)?
	tokens := c.un_tokens(t)
	brackets := tokens.inside(t.nodes[object].end, t.nodes[property].start, false).filter(c.token_is(it,
		'['))
	if brackets.len == 0 {
		return none
	}
	non_null := c.rxprag_is_regexp_array(t, abs_path, object)?
	return fix_replace_range(brackets[brackets.len - 1].start, t.nodes[member].end, '${if t.flag(member, .optional) or { false } {
		''
	} else {
		'.'
	}}groups${if non_null { '!' } else { '' }}.${name}')
}

// rxprag_is_regexp_array ports getRegExpArrayTypeKind: true for "RegExpXArray", false for "any",
// none for "unknown".
fn (mut c Checker) rxprag_is_regexp_array(t &estree.EsTree, abs_path string, node int) ?bool {
	if !c.scope_setup.type_information {
		return none
	}
	ts := t.ts_node(node)?
	mut stats := Stats{}
	c.resolve_node_types([ts], abs_path, mut stats) or { return none }
	typ := c.node_type(ts) or { return none }
	if typ.is_null() {
		return none
	}
	if rx_ts_is_any(typ) {
		return false
	}
	if c.rxprag_is_match_or_exec_array(typ) {
		return true
	}
	if rx_ts_is_union_or_intersection(typ) {
		members := c.members_of(typ) or { return none }
		for member in members {
			if !rx_ts_is_null(member) && !c.rxprag_is_match_or_exec_array(member) {
				return none
			}
		}
		return true
	}
	return none
}

// rxprag_is_match_or_exec_array ports isRegExpMatchArrayOrRegExpExecArray.
fn (mut c Checker) rxprag_is_match_or_exec_array(typ TypeResponse) bool {
	if !rx_ts_is_class_or_interface(typ) {
		return false
	}
	symbol := c.symbol_of(typ) or { return false }
	return symbol.name in ['RegExpMatchArray', 'RegExpExecArray']
}
