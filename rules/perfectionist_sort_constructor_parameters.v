module rules

import estree
import json2
import time

// Port of the `perfectionist/sort-constructor-parameters` rule of eslint-plugin-perfectionist 5.14.0
// (with rules/sort-constructor-parameters/): the parameters of the constructors that a
// `useConfigurationIf` of its options matches, sorted by their names in the groups of the options,
// each after the parameters its default value reads and the optional ones after the others, with
// all its options, the `perfectionist` settings and the fixes.

const pfcp_messages = {
	'unexpectedConstructorParametersDependencyOrder':   'Expected dependency "{{right}}" to come before "{{nodeDependentOnRight}}".'
	'missedSpacingBetweenConstructorParametersMembers': 'Missed spacing between "{{left}}" and "{{right}}".'
	'extraSpacingBetweenConstructorParametersMembers':  'Extra spacing between "{{left}}" and "{{right}}".'
	'unexpectedConstructorParametersGroupOrder':        'Expected "{{right}}" ({{rightGroup}}) to come before "{{left}}" ({{leftGroup}}).'
	'unexpectedConstructorParametersOrder':             'Expected "{{right}}" to come before "{{left}}".'
}

const pfcp_message_ids = PfMessageIds{
	missed_spacing:              'missedSpacingBetweenConstructorParametersMembers'
	extra_spacing:               'extraSpacingBetweenConstructorParametersMembers'
	unexpected_dependency_order: 'unexpectedConstructorParametersDependencyOrder'
	unexpected_group_order:      'unexpectedConstructorParametersGroupOrder'
	unexpected_order:            'unexpectedConstructorParametersOrder'
}

const pfcp_default_options = '{"fallbackSort":{"type":"unsorted"},"newlinesInside":"newlinesBetween","specialCharacters":"keep","partitionByComment":false,"partitionByNewLine":false,"newlinesBetween":"ignore","useConfigurationIf":{},"groups":["parameter"],"type":"alphabetical","ignoreCase":true,"locales":"en-US","customGroups":[],"alphabet":"","order":"asc"}'

const pfcp_all_selectors = ['parameter']
const pfcp_all_modifiers = ['decorated', 'override', 'readonly', 'protected', 'private', 'public']

fn (mut c Checker) lint_perfectionist_sort_constructor_parameters(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	t := c.es_tree(root, abs_path) or { return []Finding{} }
	mut ctx := c.pf_context(t, perfectionist_sort_constructor_parameters)
	ctx.pf_sorters([.method_definition], fn [mut c, root] (mut ctx PfContext, node int, matched []string) ! {
		t := ctx.t
		if (t.string_of(node, .kind) or { '' }) != 'constructor' || pfcp_is_overloaded(t, node) {
			return
		}
		function := t.node(node, .value) or { return }
		params := t.list(function, .params) or { return }
		// isSortable: more than one.
		if params.len <= 1 {
			return
		}
		ctx.pfcp_sort(c.scope_tree(root), params, matched)!
	})!
	stats.checked++
	stats.eval_ms += ms(sw.elapsed())
	return ctx.findings
}

// pfcp_is_overloaded ports isConstructorOverloaded: an overload signature, or a constructor of a
// class with others.
fn pfcp_is_overloaded(t &estree.EsTree, node int) bool {
	function := t.node(node, .value) or { return true }
	if t.typ(function) == .ts_empty_body_function_expression {
		return true
	}
	for member in t.list(t.nodes[node].parent, .body) or { []int{} } {
		if member != node && t.typ(member) == .method_definition
			&& (t.string_of(member, .kind) or { '' }) == 'constructor' {
			return true
		}
	}
	return false
}

// pfcp_node_name ports computeNodeName of sort-constructor-parameters: the name of the parameter,
// or the text of its pattern.
fn (ctx &PfContext) pfcp_node_name(parameter int) string {
	t := ctx.t
	mut current := parameter
	if t.typ(current) == .ts_parameter_property {
		current = t.node(current, .parameter) or { return '' }
	}
	for t.typ(current) == .assignment_pattern {
		current = t.node(current, .left) or { return '' }
	}
	if t.typ(current) == .identifier {
		return t.string_of(current, .name) or { '' }
	}
	return ctx.text(current)
}

// pfcp_modifiers ports computeParameterModifiers.
fn pfcp_modifiers(t &estree.EsTree, parameter int, is_decorated bool) []string {
	mut modifiers := []string{}
	if is_decorated {
		modifiers << 'decorated'
	}
	if t.typ(parameter) != .ts_parameter_property {
		modifiers << 'public'
		return modifiers
	}
	if pfsc_flag(t, parameter, .override) {
		modifiers << 'override'
	}
	if pfsc_flag(t, parameter, .readonly) {
		modifiers << 'readonly'
	}
	modifiers << t.string_of(parameter, .accessibility) or { 'public' }
	return modifiers
}

// pfcp_sort ports sortConstructorParameters.
fn (mut ctx PfContext) pfcp_sort(tree &ScopeTree, params []int, matched_ast_selectors []string) ! {
	t := ctx.t
	settings := pf_get_settings(ctx.settings)!
	node_names := params.filter(t.typ(it) != .rest_element).map(ctx.pfcp_node_name(it))
	is_matched, matched := ctx.pf_matched_context_options(node_names, matched_ast_selectors)!
	if !is_matched {
		return
	}
	options := pf_complete(matched, pf_decode_defaults(pfcp_default_options), settings)!
	pf_validate_custom_sort_config(options)!
	pf_validate_groups_config(options, pfcp_all_selectors, pfcp_all_modifiers)!
	pf_validate_newlines_and_partition_config(options)!
	group_matcher := pf_group_matcher(options, pfcp_all_selectors, pfcp_all_modifiers)
	mut has_reached_optional_parameters := false
	mut dependencies := PfDependencies{}
	mut partitions := [][]PfSortingNode{len: 1}
	for parameter in params {
		if t.typ(parameter) == .rest_element {
			partitions << []PfSortingNode{}
			continue
		}
		name := ctx.pfcp_node_name(parameter)
		mut decorator_names := []string{}
		for decorator in t.list(parameter, .decorators) or { []int{} } {
			decorator_names << ctx.pf_decorator_name(decorator)
		}
		group := group_matcher.compute_group(PfElement{
			name:            name
			selectors:       ['parameter']
			modifiers:       pfcp_modifiers(t, parameter, decorator_names.len > 0)
			decorator_names: decorator_names
		})!
		dependencies.names[parameter] = [name]
		// The optional parameters go after the required ones: the first starts a partition.
		inner := if t.typ(parameter) == .ts_parameter_property {
			t.node(parameter, .parameter) or { parameter }
		} else {
			parameter
		}
		if !has_reached_optional_parameters && pfsc_flag(t, inner, .optional) {
			has_reached_optional_parameters = true
			if partitions.last().len > 0 {
				partitions << []PfSortingNode{}
			}
		}
		ctx.pf_add_sorting_node(mut partitions, options, PfSortingNode{
			node:               parameter
			name:               name
			group:              group
			size:               ctx.pf_range_to_diff(parameter)
			is_eslint_disabled: ctx.pf_is_node_eslint_disabled(parameter)
		})!
	}
	nodes := pf_flat(partitions)
	dependencies.pf_populate_dependencies(nodes, ctx.pf_dependencies_outside_deferred_functions(tree,
		nodes, json2.Any([]json2.Any{}))!)
	groups := pf_opt_list(options, 'groups')
	is_node_ignored := fn [groups] (node PfSortingNode) bool {
		return pf_get_group_index(groups, node.group) == groups.len
	}
	ctx.pf_report_with_dependencies(partitions, dependencies, pf_default_comparator_computer,
		options, pfcp_message_ids, is_node_ignored)!
}
