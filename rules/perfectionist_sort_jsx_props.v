module rules

import estree
import json2
import time

// Port of the `perfectionist/sort-jsx-props` rule of eslint-plugin-perfectionist 5.14.0 (with
// rules/sort-jsx-props/): the props of a JSX element sorted by their names, those between two
// spread attributes on their own, with the `shorthand` and `multiline` modifiers, all its options
// (`tagMatchesPattern` too), the `perfectionist` settings and the fixes.

const pfjx_messages = {
	'missedSpacingBetweenJSXPropsMembers': 'Missed spacing between "{{left}}" and "{{right}}".'
	'extraSpacingBetweenJSXPropsMembers':  'Extra spacing between "{{left}}" and "{{right}}".'
	'unexpectedJSXPropsGroupOrder':        'Expected "{{right}}" ({{rightGroup}}) to come before "{{left}}" ({{leftGroup}}).'
	'unexpectedJSXPropsOrder':             'Expected "{{right}}" to come before "{{left}}".'
}

const pfjx_message_ids = PfMessageIds{
	missed_spacing:         'missedSpacingBetweenJSXPropsMembers'
	extra_spacing:          'extraSpacingBetweenJSXPropsMembers'
	unexpected_group_order: 'unexpectedJSXPropsGroupOrder'
	unexpected_order:       'unexpectedJSXPropsOrder'
}

const pfjx_default_options = '{"fallbackSort":{"type":"unsorted"},"newlinesInside":"newlinesBetween","specialCharacters":"keep","newlinesBetween":"ignore","partitionByNewLine":false,"useConfigurationIf":{},"type":"alphabetical","ignoreCase":true,"customGroups":[],"locales":"en-US","alphabet":"","order":"asc","groups":[]}'

const pfjx_all_selectors = ['prop']
const pfjx_all_modifiers = ['shorthand', 'multiline']

fn (mut c Checker) lint_perfectionist_sort_jsx_props(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	t := c.es_tree(root, abs_path) or { return []Finding{} }
	mut ctx := c.pf_context(t, perfectionist_sort_jsx_props)
	ctx.pf_sorters([.jsx_element], fn (mut ctx PfContext, node int, matched []string) ! {
		opening := ctx.t.node(node, .opening_element) or { return }
		attributes := ctx.t.list(opening, .attributes) or { return }
		// isSortable: more than one.
		if attributes.len <= 1 {
			return
		}
		ctx.pfjx_sort(opening, attributes, matched)!
	})!
	stats.checked++
	stats.eval_ms += ms(sw.elapsed())
	return ctx.findings
}

// pfjx_node_name ports computeNodeName of sort-jsx-props.
fn pfjx_node_name(t &estree.EsTree, attribute int) string {
	name := t.node(attribute, .name) or { return '' }
	if t.typ(name) == .jsx_namespaced_name {
		namespace := t.node(name, .namespace) or { return '' }
		local := t.node(name, .name) or { return '' }
		return '${t.string_of(namespace, .name) or { '' }}:${t.string_of(local, .name) or { '' }}'
	}
	return t.string_of(name, .name) or { '' }
}

// pfjx_matched_context_options ports computeMatchedContextOptions of sort-jsx-props.
fn (ctx &PfContext) pfjx_matched_context_options(opening int, attributes []int, matched_ast_selectors []string) !map[string]json2.Any {
	t := ctx.t
	node_names := attributes.filter(t.typ(it) != .jsx_spread_attribute).map(pfjx_node_name(t, it))
	for option in ctx.options {
		if option !is map[string]json2.Any {
			return map[string]json2.Any{}
		}
		object := option.as_map()
		if !pf_is_context_option_matching(object, node_names, matched_ast_selectors)! {
			continue
		}
		condition := pf_opt_object(object, 'useConfigurationIf') or { return object }
		pattern := condition['tagMatchesPattern'] or { return object }
		if !pf_truthy(pattern) {
			return object
		}
		tag := t.node(opening, .name) or { continue }
		if pf_matches(ctx.text(tag), pattern)! {
			return object
		}
	}
	return map[string]json2.Any{}
}

// pfjx_sort ports sortJsxObject.
fn (mut ctx PfContext) pfjx_sort(opening int, attributes []int, matched_ast_selectors []string) ! {
	t := ctx.t
	settings := pf_get_settings(ctx.settings)!
	matched := ctx.pfjx_matched_context_options(opening, attributes, matched_ast_selectors)!
	mut options := pf_complete(matched, pf_decode_defaults(pfjx_default_options), settings)!
	pf_validate_custom_sort_config(options)!
	pf_validate_groups_config(options, pfjx_all_selectors, pfjx_all_modifiers)!
	pf_validate_newlines_and_partition_config(options)!
	if !pf_can_report_errors(options, pf_default_comparator_computer, pfjx_message_ids, false) {
		return
	}
	group_matcher := pf_group_matcher(options, pfjx_all_selectors, pfjx_all_modifiers)
	// The settings may have a partitionByComment, which the rule does not use.
	options['partitionByComment'] = json2.Any(false)
	mut partitions := [][]PfSortingNode{len: 1}
	for attribute in attributes {
		if t.typ(attribute) == .jsx_spread_attribute {
			partitions << []PfSortingNode{}
			continue
		}
		name := pfjx_node_name(t, attribute)
		mut modifiers := []string{}
		mut value := ?string(none)
		if node := t.node(attribute, .value) {
			value = ctx.text(node)
		} else {
			modifiers << 'shorthand'
		}
		if ctx.start_line(attribute) != ctx.end_line(attribute) {
			modifiers << 'multiline'
		}
		group := group_matcher.compute_group(PfElement{
			name:      name
			value:     value
			selectors: ['prop']
			modifiers: modifiers
		})!
		ctx.pf_add_sorting_node(mut partitions, options, PfSortingNode{
			node:               attribute
			name:               name
			group:              group
			size:               ctx.pf_range_to_diff(attribute)
			is_eslint_disabled: ctx.pf_is_node_eslint_disabled(attribute)
		})!
	}
	for nodes in partitions {
		sorted := pf_sort_nodes_by_groups(nodes, pf_default_comparator_computer, options,
			false)!
		sorted_excluding_disabled := pf_sort_nodes_by_groups(nodes, pf_default_comparator_computer,
			options, true)!
		ctx.pf_report_all_errors(nodes, sorted, sorted_excluding_disabled, options, pfjx_message_ids)!
	}
}
