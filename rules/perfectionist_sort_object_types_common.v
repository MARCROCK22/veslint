module rules

import estree
import json2

// What sort-interfaces and sort-object-types of eslint-plugin-perfectionist 5.14.0 share
// (rules/sort-object-types/: sortObjectTypeElements, computeNodeName, computeNodeParentName,
// isNodeFunctionType, isMemberOptional and computeMatchedContextOptions): the members of an
// interface or of an object type sorted by their names or their types (`sortBy`), in the groups
// that the call and the construct signatures end.

// pfot_default_options are the defaultOptions of both rules.
const pfot_default_options = '{"fallbackSort":{"type":"unsorted","sortBy":"name"},"newlinesInside":"newlinesBetween","partitionByComment":false,"partitionByNewLine":false,"newlinesBetween":"ignore","specialCharacters":"keep","useConfigurationIf":{},"type":"alphabetical","ignoreCase":true,"customGroups":[],"locales":"en-US","sortBy":"name","alphabet":"","order":"asc","groups":[]}'

const pfot_all_selectors = ['index-signature', 'method', 'property', 'member']
const pfot_all_modifiers = ['multiline', 'optional', 'required']

// pfot_parent_types is objectTypeParentTypes.
const pfot_parent_types = [estree.NodeType.ts_type_alias_declaration, .ts_interface_declaration,
	.ts_property_signature, .variable_declarator, .property_definition]

// pf_name_or_value_json_schemas are the JSON schemas of commonJsonSchemas of sort-object-types and
// of sort-objects that differ from the settings' ones: their fallbackSort takes a `sortBy`.
const pf_name_or_value_json_schemas = '{"fallbackSort":{"properties":{"type":{"enum":["alphabetical","natural","line-length","custom","unsorted","subgroup-order"],"type":"string"},"order":{"enum":["asc","desc"],"type":"string"},"sortBy":{"enum":["name","value"],"type":"string"}},"additionalProperties":false,"required":["type"],"type":"object"},"sortBy":{"enum":["name","value"],"type":"string"}}'

// pfot_format_name ports formatName: without a last `,` or `;`.
fn pfot_format_name(value string) string {
	return if value.ends_with(',') || value.ends_with(';') { value[..value.len - 1] } else { value }
}

// pfot_node_name ports computeNodeName.
fn (ctx &PfContext) pfot_node_name(node int) string {
	t := ctx.t
	start := t.nodes[node].start
	match t.typ(node) {
		.ts_property_signature {
			key := t.node(node, .key) or { return '' }
			if t.typ(key) == .identifier {
				return t.string_of(key, .name) or { '' }
			}
			if t.typ(key) == .literal {
				return pf_literal_string(t, key)
			}
			end := if annotation := t.node(node, .type_annotation) {
				t.nodes[annotation].start
			} else if pfsc_flag(t, node, .optional) {
				t.nodes[node].end - 1
			} else {
				t.nodes[node].end
			}
			return ctx.src[start..end]
		}
		.ts_method_signature {
			// 'name' in node.key
			if key := t.node(node, .key) {
				if name := t.string_of(key, .name) {
					return name
				}
			}
			return pfot_format_name(ctx.text(node))
		}
		.ts_index_signature {
			end := if annotation := t.node(node, .type_annotation) {
				t.nodes[annotation].start
			} else {
				t.nodes[node].end
			}
			return pfot_format_name(ctx.src[start..end])
		}
		else {
			return pfot_format_name(ctx.text(node))
		}
	}
}

// pfot_node_parent_name ports computeNodeParentName.
fn pfot_node_parent_name(ctx &PfContext, node int) string {
	t := ctx.t
	match t.typ(node) {
		.ts_type_alias_declaration, .ts_interface_declaration {
			id := t.node(node, .id) or { return '' }
			return t.string_of(id, .name) or { '' }
		}
		.variable_declarator {
			id := t.node(node, .id) or { return '' }
			if annotation := t.node(id, .type_annotation) {
				return ctx.src[t.nodes[id].start..t.nodes[annotation].start]
			}
			return ctx.text(id)
		}
		else {
			key := t.node(node, .key) or { return '' }
			return match t.typ(key) {
				.identifier { t.string_of(key, .name) or { '' } }
				.literal { pf_literal_string(t, key) }
				else { ctx.text(key) }
			}
		}
	}
}

// pfot_parent_comments are the comments of the declaration (computeRelevantNodeForComment of
// sort-object-types).
fn pfot_parent_comments(ctx &PfContext, node int) []string {
	if ctx.t.typ(node) == .variable_declarator {
		return ctx.pf_comment_values(ctx.t.nodes[node].parent)
	}
	return ctx.pf_comment_values(node)
}

// pfot_is_node_function_type ports isNodeFunctionType.
fn pfot_is_node_function_type(t &estree.EsTree, node int) bool {
	mut current := node
	for t.typ(current) == .ts_property_signature {
		annotation := t.node(current, .type_annotation) or { break }
		current = t.node(annotation, .type_annotation) or { return false }
	}
	return match t.typ(current) {
		.ts_method_signature, .ts_function_type {
			true
		}
		.ts_union_type, .ts_intersection_type {
			(t.list(current, .types) or { []int{} }).all(pfot_is_node_function_type(t, it))
		}
		else {
			false
		}
	}
}

// pfot_matched_context_options ports computeMatchedContextOptions.
fn (ctx &PfContext) pfot_matched_context_options(elements []int, parent_nodes []int, matched_ast_selectors []string) !map[string]json2.Any {
	t := ctx.t
	node_names := elements.map(ctx.pfot_node_name(it))
	for option in ctx.options {
		if option !is map[string]json2.Any {
			return map[string]json2.Any{}
		}
		object := option.as_map()
		if !pf_is_context_option_matching(object, node_names, matched_ast_selectors)! {
			continue
		}
		condition := pf_opt_object(object, 'useConfigurationIf') or { return object }
		if !ctx.pf_matches_scoped_expressions(condition['declarationMatchesPattern'] or { json2.Any(json2.null) },
			parent_nodes, pfot_parent_types, fn (ctx &PfContext, node int) []string {
				return [pfot_node_parent_name(ctx, node)]
			})! {
			continue
		}
		has_only_numeric_keys := elements.all(t.typ(it) == .ts_property_signature
			&& pf_has_numeric_key(t, it))
		if !pf_passes_has_numeric_keys_only(condition, has_only_numeric_keys) {
			continue
		}
		if ctx.pf_matches_scoped_expressions(condition['declarationCommentMatchesPattern'] or {
			json2.Any(json2.null)
		}, parent_nodes, pfot_parent_types, pfot_parent_comments)! {
			return object
		}
	}
	return map[string]json2.Any{}
}

// pfot_sort ports sortObjectTypeElements.
fn (mut ctx PfContext) pfot_sort(elements []int, parent_nodes []int, matched_ast_selectors []string, ids PfMessageIds) ! {
	if elements.len <= 1 {
		return
	}
	t := ctx.t
	settings := pf_get_settings(ctx.settings)!
	matched := ctx.pfot_matched_context_options(elements, parent_nodes, matched_ast_selectors)!
	options := pf_complete_with_schemas(matched, pf_decode_defaults(pfot_default_options),
		settings, pf_decode_defaults(pf_name_or_value_json_schemas))!
	pf_validate_custom_sort_config(options)!
	pf_validate_groups_config(options, pfot_all_selectors, pfot_all_modifiers)!
	pf_validate_newlines_and_partition_config(options)!
	if !pf_can_report_errors(options, pf_name_or_value_comparator_computer, ids, false) {
		return
	}
	group_matcher := pf_group_matcher(options, pfot_all_selectors, pfot_all_modifiers)
	mut formatted_members := [][]PfSortingNode{len: 1}
	for element in elements {
		typ := t.typ(element)
		if typ in [.ts_call_signature_declaration, .ts_construct_signature_declaration] {
			formatted_members << []PfSortingNode{}
			continue
		}
		mut selectors := []string{}
		mut modifiers := []string{}
		if typ == .ts_index_signature {
			selectors << 'index-signature'
		}
		if pfot_is_node_function_type(t, element) {
			selectors << 'method'
		}
		if ctx.start_line(element) != ctx.end_line(element) {
			modifiers << 'multiline'
		}
		if selectors.len == 0 {
			selectors << 'property'
		}
		selectors << 'member'
		is_optional := typ != .ts_index_signature && pfsc_flag(t, element, .optional)
		modifiers << if is_optional { 'optional' } else { 'required' }
		name := ctx.pfot_node_name(element)
		mut value := ''
		if typ == .ts_property_signature {
			if annotation := t.node(element, .type_annotation) {
				if inner := t.node(annotation, .type_annotation) {
					value = ctx.text(inner)
				}
			}
		}
		group := group_matcher.compute_group(PfElement{
			name:      name
			value:     value
			selectors: selectors
			modifiers: modifiers
		})!
		mut last_node := ?int(none)
		last_part := formatted_members.last()
		if last_part.len > 0 {
			last_node = last_part.last().node
		}
		if ctx.pf_should_partition(options, last_node, element, '')! {
			formatted_members << []PfSortingNode{}
		}
		formatted_members[formatted_members.len - 1] << PfSortingNode{
			node:                             element
			name:                             name
			value:                            value
			group:                            group
			size:                             ctx.pf_range_to_diff(element)
			is_eslint_disabled:               ctx.pf_is_node_eslint_disabled(element)
			add_safety_semicolon_when_inline: true
			partition_id:                     formatted_members.len
		}
	}
	// With `sortBy: 'value'`, what has no value stays in its place.
	is_node_ignored_for_group := fn (group_options map[string]json2.Any, _group_index int, node PfSortingNode) bool {
		return pf_opt_string(group_options, 'sortBy') == 'value' && node.value == ''
	}
	mut nodes := []PfSortingNode{}
	mut sorted := []PfSortingNode{}
	mut sorted_excluding_disabled := []PfSortingNode{}
	for part in formatted_members {
		nodes << part
		sorted << pf_sort_nodes_by_groups_with(part, pf_name_or_value_comparator_computer,
			options, false, unsafe { nil }, is_node_ignored_for_group)!
		sorted_excluding_disabled << pf_sort_nodes_by_groups_with(part, pf_name_or_value_comparator_computer,
			options, true, unsafe { nil }, is_node_ignored_for_group)!
	}
	ctx.pf_report_all_errors(nodes, sorted, sorted_excluding_disabled, options, ids)!
}
