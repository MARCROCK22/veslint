module rules

import estree
import json2
import time

// Port of the `perfectionist/sort-objects` rule of eslint-plugin-perfectionist 5.14.0 (with
// rules/sort-objects/): the properties of an object, or of an object pattern, sorted by their names
// or their values (`sortBy`), those between two spread elements on their own, and those of a pattern
// after the ones their default values read (with both detections of dependencies), with all its
// options (the conditions of `useConfigurationIf` on what is around the object too), the
// `perfectionist` settings and the fixes.

const pfob_messages = {
	'unexpectedObjectsDependencyOrder':  'Expected dependency "{{right}}" to come before "{{nodeDependentOnRight}}".'
	'missedSpacingBetweenObjectMembers': 'Missed spacing between "{{left}}" and "{{right}}".'
	'extraSpacingBetweenObjectMembers':  'Extra spacing between "{{left}}" and "{{right}}".'
	'unexpectedObjectsGroupOrder':       'Expected "{{right}}" ({{rightGroup}}) to come before "{{left}}" ({{leftGroup}}).'
	'unexpectedObjectsOrder':            'Expected "{{right}}" to come before "{{left}}".'
}

const pfob_message_ids = PfMessageIds{
	missed_spacing:              'missedSpacingBetweenObjectMembers'
	extra_spacing:               'extraSpacingBetweenObjectMembers'
	unexpected_dependency_order: 'unexpectedObjectsDependencyOrder'
	unexpected_group_order:      'unexpectedObjectsGroupOrder'
	unexpected_order:            'unexpectedObjectsOrder'
}

const pfob_default_options = '{"useExperimentalDependencyDetection":true,"ignoreCallbackDependenciesPatterns":[],"fallbackSort":{"type":"unsorted"},"newlinesInside":"newlinesBetween","partitionByComputedKey":false,"partitionByNewLine":false,"partitionByComment":false,"newlinesBetween":"ignore","specialCharacters":"keep","styledComponents":true,"useConfigurationIf":{},"type":"alphabetical","ignoreCase":true,"customGroups":[],"locales":"en-US","sortBy":"name","alphabet":"","order":"asc","groups":[]}'

const pfob_all_selectors = ['method', 'property', 'member']
const pfob_all_modifiers = ['multiline']

// pfob_parent_types is objectParentTypes.
const pfob_parent_types = [estree.NodeType.variable_declarator, .call_expression, .property]

fn (mut c Checker) lint_perfectionist_sort_objects(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	t := c.es_tree(root, abs_path) or { return []Finding{} }
	mut ctx := c.pf_context(t, perfectionist_sort_objects)
	ctx.pf_sorters([.object_pattern, .object_expression], fn [mut c, root] (mut ctx PfContext, node int, matched []string) ! {
		properties := ctx.t.list(node, .properties) or { return }
		// isSortable: more than one.
		if properties.len <= 1 {
			return
		}
		ctx.pfob_sort(mut c, root, node, properties, matched)!
	})!
	stats.checked++
	stats.eval_ms += ms(sw.elapsed())
	return ctx.findings
}

// pfob_name ports computePropertyOrVariableDeclaratorName: the name of a property or of a variable.
fn pfob_name(ctx &PfContext, node int) string {
	t := ctx.t
	key := if t.typ(node) == .variable_declarator { estree.Key.id } else { estree.Key.key }
	name := t.node(node, key) or { return '' }
	return match t.typ(name) {
		.identifier { t.string_of(name, .name) or { '' } }
		.literal { pf_literal_string(t, name) }
		else { ctx.text(name) }
	}
}

// pfob_parent_comments are the comments of a parent (computeRelevantNodeForComment of
// sort-objects): those of the declaration of a variable, or of its export.
fn pfob_parent_comments(ctx &PfContext, node int) []string {
	t := ctx.t
	if t.typ(node) != .variable_declarator {
		return ctx.pf_comment_values(node)
	}
	declaration := t.nodes[node].parent
	export := t.nodes[declaration].parent
	if export >= 0 && t.typ(export) == .export_named_declaration {
		return ctx.pf_comment_values(export)
	}
	return ctx.pf_comment_values(declaration)
}

// pfob_matched_context_options ports computeMatchedContextOptions of sort-objects.
fn (ctx &PfContext) pfob_matched_context_options(node int, properties []int, matched_ast_selectors []string) !map[string]json2.Any {
	if ctx.options.len == 0 {
		return map[string]json2.Any{}
	}
	t := ctx.t
	is_destructured := t.typ(node) == .object_pattern
	no_option := json2.Any(json2.null)
	mut node_names := []string{}
	for property in properties {
		if t.typ(property) == .property {
			node_names << pfob_name(ctx, property)
		}
	}
	parent_nodes := pf_parent_nodes_with_types(t, node, -1, pfob_parent_types, false)
	for option in ctx.options {
		if option !is map[string]json2.Any {
			return map[string]json2.Any{}
		}
		object := option.as_map()
		if !pf_is_context_option_matching(object, node_names, matched_ast_selectors)! {
			continue
		}
		condition := pf_opt_object(object, 'useConfigurationIf') or { return object }
		object_type := pf_opt_string(condition, 'objectType')
		if object_type != '' && (object_type == 'destructured') != is_destructured {
			continue
		}
		if !ctx.pf_matches_scoped_expressions(condition['callingFunctionNamePattern'] or {
			no_option
		}, parent_nodes, [.call_expression], fn (ctx &PfContext, node int) []string {
			callee := ctx.t.node(node, .callee) or { return []string{} }
			return [ctx.text(callee)]
		})! {
			continue
		}
		if !ctx.pf_matches_scoped_expressions(condition['declarationMatchesPattern'] or { no_option },
			parent_nodes, [.variable_declarator, .property], fn (ctx &PfContext, node int) []string {
				return [pfob_name(ctx, node)]
			})! {
			continue
		}
		has_only_numeric_keys := !is_destructured
			&& properties.all(t.typ(it) == .property && pf_has_numeric_key(t, it))
		if !pf_passes_has_numeric_keys_only(condition, has_only_numeric_keys) {
			continue
		}
		if ctx.pf_matches_scoped_expressions(condition['declarationCommentMatchesPattern'] or {
			no_option
		}, parent_nodes, pfob_parent_types, pfob_parent_comments)! {
			return object
		}
	}
	return map[string]json2.Any{}
}

// pfob_is_style_component ports isStyleComponent: the object of a `style` prop, or the one a call of
// `css` or of `styled` takes (or the arrow function it takes gives), or one inside of it.
fn pfob_is_style_component(t &estree.EsTree, node int) bool {
	if t.typ(node) == .object_pattern {
		return false
	}
	mut parent := t.nodes[node].parent
	for parent >= 0 && t.typ(parent) == .property {
		object := t.nodes[parent].parent
		if object < 0 || t.typ(object) != .object_expression {
			break
		}
		parent = t.nodes[object].parent
	}
	if parent < 0 {
		return false
	}
	if pfob_is_style_node(t, parent) {
		return true
	}
	return t.typ(parent) == .arrow_function_expression
		&& pfob_is_style_node(t, t.nodes[parent].parent)
}

// pfob_is_style_node ports isStyleNode.
fn pfob_is_style_node(t &estree.EsTree, node int) bool {
	if t.typ(node) == .jsx_expression_container {
		attribute := t.nodes[node].parent
		if t.typ(attribute) != .jsx_attribute {
			return false
		}
		name := t.node(attribute, .name) or { return false }
		return t.typ(name) == .jsx_identifier && (t.string_of(name, .name) or { '' }) == 'style'
	}
	if t.typ(node) != .call_expression {
		return false
	}
	callee := t.node(node, .callee) or { return false }
	if pfob_is_identifier(t, callee, 'css') {
		return true
	}
	inner := match t.typ(callee) {
		.member_expression { t.node(callee, .object) or { return false } }
		.call_expression { t.node(callee, .callee) or { return false } }
		else { return false }
	}
	return pfob_is_identifier(t, inner, 'styled')
}

fn pfob_is_identifier(t &estree.EsTree, node int, name string) bool {
	return t.typ(node) == .identifier && (t.string_of(node, .name) or { '' }) == name
}

// pfob_may_contain_references ports mayContainReferences: whether an expression of the pattern, a
// default value or a computed key, may read a variable of it.
fn pfob_may_contain_references(t &estree.EsTree, node int) bool {
	pattern := if t.typ(node) == .rest_element {
		t.node(node, .argument) or { return false }
	} else {
		node
	}
	match t.typ(pattern) {
		.object_pattern {
			for property in t.list(pattern, .properties) or { []int{} } {
				if t.typ(property) == .rest_element {
					if pfob_may_contain_references(t, property) {
						return true
					}
					continue
				}
				if pfsc_flag(t, property, .computed) {
					return true
				}
				value := t.node(property, .value) or { continue }
				if pfob_may_contain_references(t, value) {
					return true
				}
			}
			return false
		}
		.array_pattern {
			for element in t.list(pattern, .elements) or { []int{} } {
				if element >= 0 && pfob_may_contain_references(t, element) {
					return true
				}
			}
			return false
		}
		.identifier {
			return false
		}
		else {
			return true
		}
	}
}

// pfob_dependency_names ports computeDependencyNames: the names of the variables of a pattern.
fn pfob_dependency_names(t &estree.EsTree, pattern int, mut out []string) {
	match t.typ(pattern) {
		.assignment_pattern {
			pfob_dependency_names(t, t.node(pattern, .left) or { return }, mut out)
		}
		.rest_element {
			pfob_dependency_names(t, t.node(pattern, .argument) or { return }, mut out)
		}
		.property {
			pfob_dependency_names(t, t.node(pattern, .value) or { return }, mut out)
		}
		.object_pattern {
			for property in t.list(pattern, .properties) or { return } {
				pfob_dependency_names(t, property, mut out)
			}
		}
		.array_pattern {
			for element in t.list(pattern, .elements) or { return } {
				if element >= 0 {
					pfob_dependency_names(t, element, mut out)
				}
			}
		}
		.identifier {
			name := t.string_of(pattern, .name) or { return }
			if name !in out {
				out << name
			}
		}
		else {}
	}
}

// pfob_node_value ports computeNodeValue: the text of the value of a property that is not a
// function, or of the default value of a property of a pattern.
fn (ctx &PfContext) pfob_node_value(value int, is_destructured bool) ?string {
	t := ctx.t
	match t.typ(value) {
		.arrow_function_expression, .function_expression {
			return none
		}
		.assignment_pattern {
			right := t.node(value, .right)?
			if t.typ(right) in [.arrow_function_expression, .function_expression] {
				return none
			}
			return ctx.text(right)
		}
		else {
			if is_destructured {
				return none
			}
			return ctx.text(value)
		}
	}
}

// pfob_sort ports sortObject.
fn (mut ctx PfContext) pfob_sort(mut c Checker, root C.vt_node, node int, properties []int, matched_ast_selectors []string) ! {
	t := ctx.t
	settings := pf_get_settings(ctx.settings)!
	is_destructured := t.typ(node) == .object_pattern
	matched := ctx.pfob_matched_context_options(node, properties, matched_ast_selectors)!
	options := pf_complete_with_schemas(matched, pf_decode_defaults(pfob_default_options),
		settings, pf_decode_defaults(pf_name_or_value_json_schemas))!
	pf_validate_custom_sort_config(options)!
	pf_validate_groups_config(options, pfob_all_selectors, pfob_all_modifiers)!
	pf_validate_newlines_and_partition_config(options)!
	if !pf_opt_truthy(options, 'styledComponents') && pfob_is_style_component(t, node) {
		return
	}
	can_have_dependencies := is_destructured && pfob_may_contain_references(t, node)
	if !pf_can_report_errors(options, pf_name_or_value_comparator_computer, pfob_message_ids,
		can_have_dependencies) {
		return
	}
	use_experimental := pf_opt_truthy(options, 'useExperimentalDependencyDetection')
	partition_by_computed_key := pf_opt_truthy(options, 'partitionByComputedKey')
	group_matcher := pf_group_matcher(options, pfob_all_selectors, pfob_all_modifiers)
	mut dependencies := PfDependencies{}
	mut partitions := [][]PfSortingNode{len: 1}
	for property in properties {
		if t.typ(property) != .property
			|| (!is_destructured && partition_by_computed_key && pfsc_flag(t, property, .computed)) {
			partitions << []PfSortingNode{}
			continue
		}
		value_node := t.node(property, .value) or { continue }
		is_method := t.typ(value_node) in [.arrow_function_expression, .function_expression]
		mut modifiers := []string{}
		if ctx.start_line(property) != ctx.end_line(property) {
			modifiers << 'multiline'
		}
		name := pfob_name(ctx, property)
		value := ctx.pfob_node_value(value_node, is_destructured)
		group := group_matcher.compute_group(PfElement{
			name:      name
			value:     value
			selectors: [if is_method { 'method' } else { 'property' }, 'member']
			modifiers: modifiers
		})!
		if can_have_dependencies {
			mut dependency_names := []string{}
			pfob_dependency_names(t, value_node, mut dependency_names)
			dependencies.names[property] = dependency_names
			if !use_experimental && t.typ(value_node) == .assignment_pattern {
				mut old_dependencies := []string{}
				if right := t.node(value_node, .right) {
					pfob_old_dependencies(t, right, mut old_dependencies)
				}
				dependencies.deps[property] = old_dependencies
			}
		}
		ctx.pf_add_sorting_node(mut partitions, options, PfSortingNode{
			node:               property
			name:               name
			value:              value or { '' }
			group:              group
			size:               ctx.pf_range_to_diff(property)
			is_eslint_disabled: ctx.pf_is_node_eslint_disabled(property)
		})!
	}
	if can_have_dependencies && use_experimental {
		nodes := pf_flat(partitions)
		dependencies.pf_populate_dependencies(nodes, ctx.pf_dependencies_outside_deferred_functions(c.scope_tree(root),
			nodes, options['ignoreCallbackDependenciesPatterns'] or { json2.Any(json2.null) })!)
	}
	ctx.pf_report_with_dependencies(partitions, dependencies, pf_name_or_value_comparator_computer,
		options, pfob_message_ids, unsafe { nil })!
}

// pfob_old_dependencies ports computeDependencies of sort-objects (the deprecated detection, used
// without useExperimentalDependencyDetection): the identifiers of a default value, but those of its
// functions.
fn pfob_old_dependencies(t &estree.EsTree, node int, mut dependencies []string) {
	mut keys := [estree.Key.expression, .object, .callee, .left, .right, .elements, .argument,
		.arguments, .properties, .expressions]
	match t.typ(node) {
		.arrow_function_expression, .function_expression {
			return
		}
		.identifier {
			dependencies << t.string_of(node, .name) or { '' }
		}
		.property {
			keys << [estree.Key.key, .value]
		}
		.conditional_expression {
			keys << [estree.Key.test, .consequent, .alternate]
		}
		else {}
	}
	for key in keys {
		for child in pfsc_old_children(t, node, key) {
			pfob_old_dependencies(t, child, mut dependencies)
		}
	}
}
