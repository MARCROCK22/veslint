module rules

import estree
import json2
import time
import treesitter { node_start }

// Port of the `perfectionist/sort-enums` rule of eslint-plugin-perfectionist 5.14.0 (with
// rules/sort-enums/): the members of an enum whose members all have a value, sorted by their names
// or their values (`sortByValue`), each after the members its value reads (with both detections of
// dependencies), with all its options, the `perfectionist` settings and the fixes.

const pfen_messages = {
	'unexpectedEnumsDependencyOrder':   'Expected dependency "{{right}}" to come before "{{nodeDependentOnRight}}".'
	'missedSpacingBetweenEnumsMembers': 'Missed spacing between "{{left}}" and "{{right}}".'
	'extraSpacingBetweenEnumsMembers':  'Extra spacing between "{{left}}" and "{{right}}".'
	'unexpectedEnumsGroupOrder':        'Expected "{{right}}" ({{rightGroup}}) to come before "{{left}}" ({{leftGroup}}).'
	'unexpectedEnumsOrder':             'Expected "{{right}}" to come before "{{left}}".'
}

const pfen_message_ids = PfMessageIds{
	missed_spacing:              'missedSpacingBetweenEnumsMembers'
	extra_spacing:               'extraSpacingBetweenEnumsMembers'
	unexpected_dependency_order: 'unexpectedEnumsDependencyOrder'
	unexpected_group_order:      'unexpectedEnumsGroupOrder'
	unexpected_order:            'unexpectedEnumsOrder'
}

const pfen_default_options = '{"useExperimentalDependencyDetection":true,"fallbackSort":{"type":"unsorted"},"newlinesInside":"newlinesBetween","sortByValue":"ifNumericEnum","partitionByComment":false,"partitionByNewLine":false,"specialCharacters":"keep","newlinesBetween":"ignore","useConfigurationIf":{},"type":"alphabetical","ignoreCase":true,"locales":"en-US","customGroups":[],"alphabet":"","order":"asc","groups":[]}'

fn (mut c Checker) lint_perfectionist_sort_enums(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	t := c.es_tree(root, abs_path) or { return []Finding{} }
	mut ctx := c.pf_context(t, perfectionist_sort_enums)
	ctx.pf_sorters([.ts_enum_declaration], fn [mut c, root] (mut ctx PfContext, node int, matched []string) ! {
		body := ctx.t.node(node, .body) or { return }
		members := ctx.t.list(body, .members) or { return }
		// isSortable: more than one.
		if members.len <= 1 {
			return
		}
		for member in members {
			ctx.t.node(member, .initializer) or { return }
		}
		ctx.pfen_sort_enum(c.scope_tree(root), node, members, matched)!
	})!
	stats.checked++
	stats.eval_ms += ms(sw.elapsed())
	return ctx.findings
}

// pfen_node_name ports computeNodeName of sort-enums: the value of a literal name, or its text.
fn (ctx &PfContext) pfen_node_name(member int) string {
	id := ctx.t.node(member, .id) or { return '' }
	return if ctx.t.typ(id) == .literal { pf_literal_string(ctx.t, id) } else { ctx.text(id) }
}

// pfen_sort_enum ports sortEnum.
fn (mut ctx PfContext) pfen_sort_enum(tree &ScopeTree, node int, members []int, matched_ast_selectors []string) ! {
	t := ctx.t
	settings := pf_get_settings(ctx.settings)!
	node_names := members.map(ctx.pfen_node_name(it))
	_, matched := ctx.pf_matched_context_options(node_names, matched_ast_selectors)!
	options := pf_complete(matched, pf_decode_defaults(pfen_default_options), settings)!
	pf_validate_custom_sort_config(options)!
	pf_validate_groups_config(options, [], [])!
	pf_validate_newlines_and_partition_config(options)!
	use_experimental := pf_opt_truthy(options, 'useExperimentalDependencyDetection')
	mut enum_name := ''
	if id := t.node(node, .id) {
		enum_name = t.string_of(id, .name) or { '' }
	}
	group_matcher := pf_group_matcher(options, [], [])
	mut numbers := []f64{}
	for member in members {
		initializer := t.node(member, .initializer) or { continue }
		numbers << pfen_expression_number_value(t, initializer) or { break }
	}
	is_numeric_enum := numbers.len == members.len
	mut dependencies := PfDependencies{}
	mut partitions := [][]PfSortingNode{len: 1}
	for i, member in members {
		initializer := t.node(member, .initializer) or { continue }
		name := node_names[i]
		group := group_matcher.compute_group(PfElement{
			name:  name
			value: ctx.text(initializer)
		})!
		// `value`: what the comparators of sortByValue read, the number of a numeric enum or the
		// value of a literal.
		value := if is_numeric_enum {
			js_number_to_string(numbers[i])
		} else if t.typ(initializer) == .literal && t.get(initializer, .value) !is estree.Null {
			pf_literal_string(t, initializer)
		} else {
			''
		}
		dependencies.names[member] = [name]
		if !use_experimental {
			dependencies.deps[member] = pfen_old_dependencies(t, initializer, enum_name)
		}
		ctx.pf_add_sorting_node(mut partitions, options, PfSortingNode{
			node:               member
			name:               name
			value:              value
			group:              group
			size:               ctx.pf_range_to_diff(member)
			is_eslint_disabled: ctx.pf_is_node_eslint_disabled(member)
		})!
	}
	if use_experimental {
		nodes := pf_flat(partitions)
		additional := fn [ctx, tree, nodes, node_names, members, enum_name] (reference int, referencing PfSortingNode) []PfSortingNode {
			ref := tree.references[reference]
			if ref.name != enum_name {
				return []PfSortingNode{}
			}
			identifier := pf_estree_identifier_at(ctx.t, node_start(ref.identifier)) or {
				return []PfSortingNode{}
			}
			related := pfen_member_expression_identifiers(ctx.t, identifier, referencing.node)
			return nodes.filter(it.name in related)
		}
		dependencies.pf_populate_dependencies(nodes, ctx.pf_dependencies_by_sorting_node(tree,
			nodes, PfDependencyComputers{
			additional: additional
		}))
	}
	computer := fn [is_numeric_enum] (options map[string]json2.Any) PfComparator {
		return pfen_comparator(options, is_numeric_enum)
	}
	ctx.pf_report_with_dependencies(partitions, dependencies, computer, options, pfen_message_ids,
		unsafe { nil })!
}

// pfen_comparator ports buildComparatorByOptionsComputer.
fn pfen_comparator(options map[string]json2.Any, is_numeric_enum bool) PfComparator {
	sort_by_value := match pf_opt_string(options, 'sortByValue') {
		'always' { true }
		'ifNumericEnum' { is_numeric_enum }
		else { false }
	}
	if !sort_by_value {
		return pf_default_comparator_computer(options)
	}
	if !is_numeric_enum {
		return pf_value_comparator_computer(options)
	}
	// byNumericValueComparatorComputer
	return match pf_opt_string(options, 'type') {
		'subgroup-order' {
			pf_default_comparator_computer(options)
		}
		'unsorted' {
			PfComparator{
				unsorted: true
			}
		}
		else {
			settings := pf_compare_settings(options)
			PfComparator{
				cmp: fn [settings] (a &PfSortingNode, b &PfSortingNode) int {
					return pf_compare_naturally(a.value, b.value, settings)
				}
			}
		}
	}
}

// pfen_member_expression_identifiers ports computeMemberExpressionIdentifiers: the names of the
// properties of the member expressions right around the identifier (`Enum.a.b`).
fn pfen_member_expression_identifiers(t &estree.EsTree, identifier int, max_parent int) []string {
	mut out := []string{}
	for member in pf_parent_nodes_with_types(t, identifier, max_parent, [.member_expression], true) {
		if name := pfen_property_name(t, member) {
			out << name
		}
	}
	return out
}

// pfen_property_name ports computeMemberExpressionPropertyName: the name of an identifier or the
// value of a string literal.
fn pfen_property_name(t &estree.EsTree, member int) ?string {
	property := t.node(member, .property)?
	if t.typ(property) == .identifier {
		return t.string_of(property, .name)
	}
	if t.typ(property) == .literal {
		return t.string_of(property, .value)
	}
	return none
}

// pfen_old_dependencies ports computeDependencies of sort-enums (the deprecated detection, used
// without useExperimentalDependencyDetection): the identifiers of the expression and the members of
// the enum it reads.
fn pfen_old_dependencies(t &estree.EsTree, expression int, enum_name string) []string {
	mut dependencies := []string{}
	mut stack := [expression]
	for stack.len > 0 {
		node := stack.pop()
		match t.typ(node) {
			.member_expression {
				object := t.node(node, .object) or { -1 }
				if object >= 0 && t.typ(object) == .identifier
					&& (t.string_of(object, .name) or { '' }) == enum_name {
					if name := pfen_property_name(t, node) {
						dependencies << name
					}
				}
			}
			.identifier {
				dependencies << t.string_of(node, .name) or { '' }
			}
			else {}
		}
		for key in [estree.Key.alternate, .argument, .arguments, .callee, .consequent, .elements,
			.expressions, .key, .left, .object, .properties, .right, .test, .value] {
			stack << pfsc_old_children(t, node, key)
		}
	}
	return dependencies
}

// pfen_expression_number_value ports computeExpressionNumberValue: the number of an expression of
// number literals and operators.
fn pfen_expression_number_value(t &estree.EsTree, expression int) ?f64 {
	match t.typ(expression) {
		.literal {
			value := t.get(expression, .value)
			if value is f64 {
				return value
			}
			return none
		}
		.binary_expression {
			left := pfen_expression_number_value(t, t.node(expression, .left)?)?
			right := pfen_expression_number_value(t, t.node(expression, .right)?)?
			operator := t.string_of(expression, .operator)?
			if operator !in ['**', '>>', '<<', '+', '-', '*', '/', '%', '|', '&', '^'] {
				return none
			}
			return stv_numeric_operation(operator, js_any_number(left), js_any_number(right))?.number
		}
		.unary_expression {
			argument := pfen_expression_number_value(t, t.node(expression, .argument)?)?
			operator := t.string_of(expression, .operator)?
			if operator == '+' {
				return argument
			}
			if operator == '-' {
				return -argument
			}
			if operator == '~' {
				return f64(~stv_to_int32(argument))
			}
			return none
		}
		else {
			return none
		}
	}
}
