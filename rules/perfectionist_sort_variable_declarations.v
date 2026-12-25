module rules

import estree
import json2
import time

// Port of the `perfectionist/sort-variable-declarations` rule of eslint-plugin-perfectionist 5.14.0
// (with rules/sort-variable-declarations/): the variables of a declaration sorted by their names,
// each after the ones it reads (with both detections of dependencies), with the `initialized` and
// `uninitialized` selectors, all its options, the `perfectionist` settings and the fixes.

const pfvd_messages = {
	'unexpectedVariableDeclarationsDependencyOrder':   'Expected dependency "{{right}}" to come before "{{nodeDependentOnRight}}".'
	'missedSpacingBetweenVariableDeclarationsMembers': 'Missed spacing between "{{left}}" and "{{right}}".'
	'extraSpacingBetweenVariableDeclarationsMembers':  'Extra spacing between "{{left}}" and "{{right}}".'
	'unexpectedVariableDeclarationsGroupOrder':        'Expected "{{right}}" ({{rightGroup}}) to come before "{{left}}" ({{leftGroup}}).'
	'unexpectedVariableDeclarationsOrder':             'Expected "{{right}}" to come before "{{left}}".'
}

const pfvd_message_ids = PfMessageIds{
	missed_spacing:              'missedSpacingBetweenVariableDeclarationsMembers'
	extra_spacing:               'extraSpacingBetweenVariableDeclarationsMembers'
	unexpected_dependency_order: 'unexpectedVariableDeclarationsDependencyOrder'
	unexpected_group_order:      'unexpectedVariableDeclarationsGroupOrder'
	unexpected_order:            'unexpectedVariableDeclarationsOrder'
}

const pfvd_default_options = '{"useExperimentalDependencyDetection":true,"ignoreCallbackDependenciesPatterns":[],"fallbackSort":{"type":"unsorted"},"newlinesInside":"newlinesBetween","specialCharacters":"keep","partitionByNewLine":false,"partitionByComment":false,"newlinesBetween":"ignore","useConfigurationIf":{},"type":"alphabetical","customGroups":[],"ignoreCase":true,"locales":"en-US","alphabet":"","order":"asc","groups":[]}'

const pfvd_all_selectors = ['initialized', 'uninitialized']

fn (mut c Checker) lint_perfectionist_sort_variable_declarations(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	t := c.es_tree(root, abs_path) or { return []Finding{} }
	mut ctx := c.pf_context(t, perfectionist_sort_variable_declarations)
	ctx.pf_sorters([.variable_declaration], fn [mut c, root] (mut ctx PfContext, node int, matched []string) ! {
		declarations := ctx.t.list(node, .declarations) or { return }
		// isSortable: more than one.
		if declarations.len <= 1 {
			return
		}
		ctx.pfvd_sort(c.scope_tree(root), declarations, matched)!
	})!
	stats.checked++
	stats.eval_ms += ms(sw.elapsed())
	return ctx.findings
}

// pfvd_node_name ports computeNodeName of sort-variable-declarations: the name of the variable, or
// the text of a pattern.
fn (ctx &PfContext) pfvd_node_name(declaration int) string {
	id := ctx.t.node(declaration, .id) or { return '' }
	if ctx.t.typ(id) == .identifier {
		return ctx.t.string_of(id, .name) or { '' }
	}
	return ctx.text(id)
}

// pfvd_sort ports sortVariableDeclaration.
fn (mut ctx PfContext) pfvd_sort(tree &ScopeTree, declarations []int, matched_ast_selectors []string) ! {
	t := ctx.t
	settings := pf_get_settings(ctx.settings)!
	node_names := declarations.map(ctx.pfvd_node_name(it))
	_, matched := ctx.pf_matched_context_options(node_names, matched_ast_selectors)!
	options := pf_complete(matched, pf_decode_defaults(pfvd_default_options), settings)!
	pf_validate_custom_sort_config(options)!
	pf_validate_newlines_and_partition_config(options)!
	pf_validate_groups_config(options, pfvd_all_selectors, [])!
	use_experimental := pf_opt_truthy(options, 'useExperimentalDependencyDetection')
	group_matcher := pf_group_matcher(options, pfvd_all_selectors, [])
	mut dependencies := PfDependencies{}
	mut partitions := [][]PfSortingNode{len: 1}
	for i, declaration in declarations {
		name := node_names[i]
		initializer := t.node(declaration, .init) or { -1 }
		group := group_matcher.compute_group(PfElement{
			name:      name
			selectors: [if initializer >= 0 { 'initialized' } else { 'uninitialized' }]
		})!
		dependencies.names[declaration] = [name]
		if !use_experimental {
			mut old_dependencies := []string{}
			if id := t.node(declaration, .id) {
				pfvd_old_dependencies(t, id, mut old_dependencies)
			}
			if initializer >= 0 {
				pfvd_old_dependencies(t, initializer, mut old_dependencies)
			}
			dependencies.deps[declaration] = old_dependencies
		}
		ctx.pf_add_sorting_node(mut partitions, options, PfSortingNode{
			node:               declaration
			name:               name
			group:              group
			size:               ctx.pf_range_to_diff(declaration)
			is_eslint_disabled: ctx.pf_is_node_eslint_disabled(declaration)
		})!
	}
	if use_experimental {
		nodes := pf_flat(partitions)
		dependencies.pf_populate_dependencies(nodes, ctx.pf_dependencies_outside_deferred_functions(tree,
			nodes, options['ignoreCallbackDependenciesPatterns'] or { json2.Any(json2.null) })!)
	}
	ctx.pf_report_with_dependencies(partitions, dependencies, pf_default_comparator_computer,
		options, pfvd_message_ids, unsafe { nil })!
}

// pfvd_old_dependencies ports computeExpressionDependencies (the deprecated detection, used without
// useExperimentalDependencyDetection): the identifiers of an expression, but those of the functions
// that are not called right away.
fn pfvd_old_dependencies(t &estree.EsTree, node int, mut dependencies []string) {
	match t.typ(node) {
		.arrow_function_expression, .function_expression {
			if !pf_is_node_immediately_called(t, node) {
				return
			}
			if body := t.node(node, .body) {
				pfvd_old_dependencies(t, body, mut dependencies)
			}
			return
		}
		.conditional_expression {
			for key in [estree.Key.test, .consequent, .alternate] {
				pfvd_old_dependencies_of(t, node, key, mut dependencies)
			}
		}
		.block_statement {
			pfvd_old_dependencies_of(t, node, .body, mut dependencies)
		}
		.identifier {
			dependencies << t.string_of(node, .name) or { '' }
		}
		.property {
			if pfsc_flag(t, node, .computed) {
				pfvd_old_dependencies_of(t, node, .key, mut dependencies)
			}
			pfvd_old_dependencies_of(t, node, .value, mut dependencies)
		}
		else {}
	}
	for key in [estree.Key.expression, .object, .callee, .left, .right, .elements, .argument,
		.arguments, .properties, .expressions] {
		pfvd_old_dependencies_of(t, node, key, mut dependencies)
	}
}

fn pfvd_old_dependencies_of(t &estree.EsTree, node int, key estree.Key, mut dependencies []string) {
	for child in pfsc_old_children(t, node, key) {
		pfvd_old_dependencies(t, child, mut dependencies)
	}
}
