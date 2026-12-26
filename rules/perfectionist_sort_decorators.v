module rules

import json2
import time

// Port of the `perfectionist/sort-decorators` rule of eslint-plugin-perfectionist 5.14.0: the
// decorators of the classes, their properties, accessors and methods and the parameters of those,
// sorted by their names, with all its options, the `perfectionist` settings and the fixes.

const pfde_messages = {
	'missedSpacingBetweenDecorators': 'Missed spacing between "{{left}}" and "{{right}}".'
	'extraSpacingBetweenDecorators':  'Extra spacing between "{{left}}" and "{{right}}".'
	'unexpectedDecoratorsGroupOrder': 'Expected "{{right}}" ({{rightGroup}}) to come before "{{left}}" ({{leftGroup}}).'
	'unexpectedDecoratorsOrder':      'Expected "{{right}}" to come before "{{left}}".'
}

const pfde_message_ids = PfMessageIds{
	missed_spacing:         'missedSpacingBetweenDecorators'
	extra_spacing:          'extraSpacingBetweenDecorators'
	unexpected_group_order: 'unexpectedDecoratorsGroupOrder'
	unexpected_order:       'unexpectedDecoratorsOrder'
}

const pfde_default_options = '{"fallbackSort":{"type":"unsorted"},"newlinesInside":"newlinesBetween","specialCharacters":"keep","partitionByComment":false,"partitionByNewLine":false,"newlinesBetween":"ignore","sortOnProperties":true,"sortOnParameters":true,"sortOnAccessors":true,"type":"alphabetical","sortOnClasses":true,"sortOnMethods":true,"ignoreCase":true,"customGroups":[],"locales":"en-US","alphabet":"","order":"asc","groups":[]}'

// lint_perfectionist_sort_decorators ports the rule's `create`: the options, checked once for the
// file, and the listeners.
fn (mut c Checker) lint_perfectionist_sort_decorators(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	t := c.es_tree(root, abs_path) or { return []Finding{} }
	mut ctx := c.pf_context(t, perfectionist_sort_decorators)
	settings := pf_get_settings(ctx.settings)!
	first_option := if ctx.options.len > 0 && ctx.options[0] is map[string]json2.Any {
		ctx.options[0].as_map()
	} else {
		map[string]json2.Any{}
	}
	options := pf_complete(first_option, pf_decode_defaults(pfde_default_options), settings)!
	pf_validate_custom_sort_config(options)!
	pf_validate_groups_config(options, [], [])!
	pf_validate_newlines_and_partition_config(options)!
	group_matcher := pf_group_matcher(options, [], [])
	for step in t.steps() {
		if step.leave {
			continue
		}
		node := step.node
		match t.typ(node) {
			.decorator {
				if !pf_opt_truthy(options, 'sortOnParameters') {
					continue
				}
				// A parameter of a method: the decorators of the others are of a TSParameterProperty or
				// of an AssignmentPattern.
				parent := t.nodes[node].parent
				if parent < 0 || t.typ(parent) != .identifier {
					continue
				}
				function := t.nodes[parent].parent
				if function < 0 || t.typ(function) != .function_expression {
					continue
				}
				decorators := t.list(parent, .decorators) or { continue }
				if decorators.len == 0 || decorators[0] != node {
					continue
				}
				ctx.pfde_sort(decorators, options, group_matcher) or {
					c.visiting(t.nodes[node].ts)
					return err
				}
			}
			.property_definition, .accessor_property, .method_definition, .class_declaration {
				option := match t.typ(node) {
					.property_definition { 'sortOnProperties' }
					.accessor_property { 'sortOnAccessors' }
					.method_definition { 'sortOnMethods' }
					else { 'sortOnClasses' }
				}
				if pf_opt_truthy(options, option) {
					decorators := t.list(node, .decorators) or { continue }
					ctx.pfde_sort(decorators, options, group_matcher) or {
						c.visiting(t.nodes[node].ts)
						return err
					}
				}
			}
			else {}
		}
	}
	stats.checked++
	stats.eval_ms += ms(sw.elapsed())
	return ctx.findings
}

// pfde_sort ports sortDecorators.
fn (mut ctx PfContext) pfde_sort(decorators []int, options map[string]json2.Any, group_matcher PfGroupMatcher) ! {
	// isSortable: more than one.
	if decorators.len <= 1 {
		return
	}
	mut partitions := [][]PfSortingNode{len: 1}
	for decorator in decorators {
		name := ctx.pf_decorator_name(decorator)
		ctx.pf_add_sorting_node(mut partitions, options, PfSortingNode{
			node:               decorator
			name:               name
			group:              group_matcher.compute_group(PfElement{ name: name })!
			size:               ctx.pf_range_to_diff(decorator)
			is_eslint_disabled: ctx.pf_is_node_eslint_disabled(decorator)
		})!
	}
	mut sorted := []PfSortingNode{}
	mut sorted_excluding_disabled := []PfSortingNode{}
	for partition in partitions {
		sorted << pf_sort_nodes_by_groups(partition, pf_default_comparator_computer, options,
			false)!
		sorted_excluding_disabled << pf_sort_nodes_by_groups(partition, pf_default_comparator_computer,
			options, true)!
	}
	ctx.pf_report_all_errors_full(pf_flat(partitions), sorted, sorted_excluding_disabled,
		options, pfde_message_ids, PfReportExtras{
			ignore_first_node_highest_block_comment: true
		})!
}
