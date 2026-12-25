module rules

import estree
import json2
import time
import treesitter { node_start }

// Port of the `perfectionist/sort-modules` rule of eslint-plugin-perfectionist 5.14.0 (with
// rules/sort-modules/): the enums, interfaces, types, classes and functions of a file, of its
// namespaces and of its module blocks, sorted in the groups of the options by their names (or by
// where they are used, the `usage` type), each class and enum after the ones it runs with (with both
// detections of dependencies), the overload signatures of a function kept with it, with all its
// options, the `perfectionist` settings and the fixes. The `tsconfig` option reads the compiler
// options of the closest tsconfig through tsgo, as sort-imports does.

const pfmo_messages = {
	'unexpectedModulesDependencyOrder':   'Expected dependency "{{right}}" to come before "{{nodeDependentOnRight}}".'
	'missedSpacingBetweenModulesMembers': 'Missed spacing between "{{left}}" and "{{right}}".'
	'extraSpacingBetweenModulesMembers':  'Extra spacing between "{{left}}" and "{{right}}".'
	'unexpectedModulesGroupOrder':        'Expected "{{right}}" ({{rightGroup}}) to come before "{{left}}" ({{leftGroup}}).'
	'unexpectedModulesOrder':             'Expected "{{right}}" to come before "{{left}}".'
}

const pfmo_message_ids = PfMessageIds{
	missed_spacing:              'missedSpacingBetweenModulesMembers'
	extra_spacing:               'extraSpacingBetweenModulesMembers'
	unexpected_dependency_order: 'unexpectedModulesDependencyOrder'
	unexpected_group_order:      'unexpectedModulesGroupOrder'
	unexpected_order:            'unexpectedModulesOrder'
}

const pfmo_default_options = '{"groups":["declare-enum","export-enum","enum",["declare-interface","declare-type"],["export-interface","export-type"],["interface","type"],"declare-class","class","export-class","declare-function","export-function","function"],"useExperimentalDependencyDetection":true,"newlinesBetweenOverloadSignatures":0,"fallbackSort":{"type":"unsorted"},"newlinesInside":"newlinesBetween","additionalModuleBlockTypes":[],"tsconfig":{"rootDir":""},"sortArrowFunctions":false,"partitionByComment":false,"partitionByNewLine":false,"newlinesBetween":"ignore","specialCharacters":"keep","type":"alphabetical","ignoreCase":true,"customGroups":[],"locales":"en-US","alphabet":"","order":"asc"}'

// pfmo_common_json_schemas are the JSON schemas of commonJsonSchemas of sort-modules that differ from
// the settings' ones: their types have `usage`.
const pfmo_common_json_schemas = '{"fallbackSort":{"properties":{"type":{"enum":["alphabetical","natural","line-length","custom","unsorted","subgroup-order","usage"],"type":"string"},"order":{"enum":["asc","desc"],"type":"string"}},"additionalProperties":false,"required":["type"],"type":"object"},"type":{"enum":["alphabetical","natural","line-length","custom","unsorted","subgroup-order","usage"],"type":"string"}}'

const pfmo_all_selectors = ['enum', 'function', 'interface', 'type', 'class']
const pfmo_all_modifiers = ['arrow', 'declare', 'default', 'async', 'decorated', 'export']

// PfmoSetup is what the rule computes once for the file.
struct PfmoSetup {
	options       map[string]json2.Any
	group_matcher PfGroupMatcher
	// emitDecoratorMetadata of computeDependenciesBySortingNode
	emit_decorator_metadata bool
	block_types             []string
}

// PfmoNode is what SortModulesSortingNode has over SortingNode.
struct PfmoNode {
mut:
	block_id     int
	is_hard      bool // dependencyDetection: 'hard'
	dependencies []string
}

// PfmoDetails ports ParsableNodeDetails and NonParsableNodeDetails, the latter without a name.
struct PfmoDetails {
mut:
	name                             string
	selector                         string
	modifiers                        []string
	decorators                       []int
	dependencies                     []string
	is_hard                          bool
	add_safety_semicolon_when_inline bool
	should_partition_after_node      bool
	module_block                     int = -1
}

fn (mut c Checker) lint_perfectionist_sort_modules(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	t := c.es_tree(root, abs_path) or { return []Finding{} }
	mut ctx := c.pf_context(t, perfectionist_sort_modules)
	settings := pf_get_settings(ctx.settings)!
	user_options := if ctx.options.len > 0 && ctx.options[0] is map[string]json2.Any {
		ctx.options[0].as_map()
	} else {
		map[string]json2.Any{}
	}
	options := pf_complete_with_schemas(user_options, pf_decode_defaults(pfmo_default_options),
		settings, pf_decode_defaults(pfmo_common_json_schemas))!
	pf_validate_custom_sort_config(options)!
	pf_validate_groups_config(options, pfmo_all_selectors, pfmo_all_modifiers)!
	pf_validate_newlines_and_partition_config(options)!
	mut emit_decorator_metadata := true
	if tsconfig_option := pf_opt_object(options, 'tsconfig') {
		root_dir := pf_opt_string(tsconfig_option, 'rootDir')
		if root_dir != '' && pf_opt_truthy(options, 'useExperimentalDependencyDetection') {
			filename := if 'filename' in tsconfig_option {
				pf_opt_string(tsconfig_option, 'filename')
			} else {
				'tsconfig.json'
			}
			config := c.pfsi_read_closest_ts_config(filename, root_dir, abs_path)!
			emit_decorator_metadata = c.client != unsafe { nil }
				&& c.client.config_emits_decorator_metadata(config.path)!
		}
	}
	mut block_types := ['SvelteScriptElement']
	block_types << pf_string_list(pf_opt_list(options, 'additionalModuleBlockTypes'))
	setup := &PfmoSetup{
		options:                 options
		group_matcher:           pf_group_matcher(options, pfmo_all_selectors, pfmo_all_modifiers)
		emit_decorator_metadata: emit_decorator_metadata
		block_types:             block_types
	}
	for body in c.pfmo_modules(t) {
		ctx.pfmo_analyze_module(mut c, root, body, setup) or {
			c.visiting_program(root)
			return err
		}
	}
	stats.checked++
	stats.eval_ms += ms(sw.elapsed())
	return ctx.findings
}

// pfmo_modules are the statements of the program. The Program of a .svelte file has a
// SvelteScriptElement for each script, a module block of its own.
fn (c &Checker) pfmo_modules(t &estree.EsTree) [][]int {
	body := t.list(t.root, .body) or { return [][]int{} }
	if !c.is_svelte() {
		return [body]
	}
	mut out := [][]int{}
	mut last_script := -1
	for statement in body {
		if c.svelte_wrapper_es_statement(t, statement) {
			continue
		}
		script, _ := c.ix_script_range(t.nodes[statement].start) or { continue }
		if script != last_script {
			out << []int{}
			last_script = script
		}
		out[out.len - 1] << statement
	}
	return out
}

// pfmo_analyze_module ports analyzeModule.
fn (mut ctx PfContext) pfmo_analyze_module(mut c Checker, root C.vt_node, body []int, setup &PfmoSetup) ! {
	t := ctx.t
	options := setup.options
	use_experimental := pf_opt_truthy(options, 'useExperimentalDependencyDetection')
	sort_arrow_functions := pf_opt_truthy(options, 'sortArrowFunctions')
	mut infos := map[int]PfmoNode{}
	mut arrow_functions := map[int]bool{}
	mut non_declare_classes_or_enums := map[int]bool{}
	mut partitions := [][]PfSortingNode{len: 1}
	mut block_id := 0
	for node in body {
		if t.typ(node).type_name() in setup.block_types {
			// computeAdditionalModuleStatements
			if statements := t.list(node, .body) {
				partitions << []PfSortingNode{}
				block_id++
				ctx.pfmo_analyze_module(mut c, root, statements, setup)!
				continue
			}
		}
		match t.typ(node) {
			.export_default_declaration, .export_named_declaration, .ts_interface_declaration,
			.ts_type_alias_declaration, .function_declaration, .ts_module_declaration,
			.variable_declaration, .ts_declare_function, .ts_enum_declaration, .class_declaration {
			}
			.ts_import_equals_declaration, .expression_statement, .ts_export_assignment,
			.do_while_statement, .labeled_statement, .return_statement, .switch_statement,
			.while_statement, .for_in_statement, .for_of_statement, .throw_statement,
			.block_statement, .with_statement, .for_statement, .try_statement, .if_statement {
				partitions << []PfSortingNode{}
				block_id++
				continue
			}
			else {
				continue
			}
		}
		details := pfmo_node_details(t, node, use_experimental, sort_arrow_functions)
		if details.selector == '' || details.name == '' {
			if details.should_partition_after_node {
				partitions << []PfSortingNode{}
				block_id++
			}
			if details.module_block >= 0 {
				ctx.pfmo_analyze_module(mut c, root, t.list(details.module_block, .body) or {
					[]int{}
				}, setup)!
			}
			continue
		}
		if 'arrow' in details.modifiers {
			arrow_functions[node] = true
		} else if details.selector in ['class', 'enum'] && 'declare' !in details.modifiers {
			non_declare_classes_or_enums[node] = true
		}
		group := setup.group_matcher.compute_group(PfElement{
			name:            details.name
			selectors:       [details.selector]
			modifiers:       details.modifiers
			decorator_names: details.decorators.map(ctx.pf_decorator_name(it))
		})!
		infos[node] = PfmoNode{
			block_id:     block_id
			is_hard:      details.is_hard
			dependencies: details.dependencies
		}
		ctx.pf_add_sorting_node(mut partitions, options, PfSortingNode{
			node:                             node
			name:                             details.name
			group:                            group
			size:                             ctx.pf_range_to_diff(node)
			is_eslint_disabled:               ctx.pf_is_node_eslint_disabled(node)
			add_safety_semicolon_when_inline: details.add_safety_semicolon_when_inline
			has_implicit_decorators:          true
			implicit_decorators:              details.decorators
		})!
	}
	partitions = pfmo_split_groups_at_arrow_functions(partitions, arrow_functions, non_declare_classes_or_enums, mut
		infos)
	implementation_of := pfmo_populate_overload_signatures(t, mut partitions, mut infos)
	nodes := pf_flat(partitions)
	if nodes.len < 2 {
		return
	}
	mut dependencies := PfDependencies{}
	for sorting_node in nodes {
		dependencies.names[sorting_node.node] = [sorting_node.name]
		dependencies.deps[sorting_node.node] = infos[sorting_node.node].dependencies
	}
	if use_experimental && nodes.any(infos[it.node].is_hard) {
		dependencies.pf_populate_dependencies(nodes, ctx.pfmo_hard_dependencies(c.scope_tree(root),
			nodes, infos, setup.emit_decorator_metadata))
	}
	pfmo_limit_dependencies_to_blocks(nodes, infos, mut dependencies)
	groups := pf_opt_list(options, 'groups')
	is_node_ignored := fn [groups] (sorting_node PfSortingNode) bool {
		return pf_get_group_index(groups, sorting_node.group) == groups.len
	}
	has_usage := pfmo_has_usage(json2.Any(options))
	mut sorted := []PfSortingNode{}
	mut sorted_excluding_disabled := []PfSortingNode{}
	for partition in partitions {
		for ignore_eslint_disabled in [false, true] {
			computer := if has_usage {
				pfmo_comparator_computer(ctx.pfmo_usage(c.scope_tree(root), partition, use_experimental,
					ignore_eslint_disabled))
			} else {
				PfComparatorComputer(pf_default_comparator_computer)
			}
			result := pf_sort_nodes_by_groups_with(partition, computer, options, ignore_eslint_disabled,
				is_node_ignored, unsafe { nil })!
			if ignore_eslint_disabled {
				sorted_excluding_disabled << result
			} else {
				sorted << result
			}
		}
	}
	sorted = dependencies.pf_sort_nodes_by_dependencies(sorted, false)
	sorted_excluding_disabled = dependencies.pf_sort_nodes_by_dependencies(sorted_excluding_disabled,
		true)
	ctx.pf_report_all_errors_full(nodes, sorted, sorted_excluding_disabled, options, pfmo_message_ids,
		PfReportExtras{
			dependencies:    dependencies
			newlines_getter: pf_overload_signature_newlines_getter(implementation_of, options)
		})!
}

// pfmo_node_details ports computeNodeDetails.
fn pfmo_node_details(t &estree.EsTree, node int, use_experimental bool, sort_arrow_functions bool) PfmoDetails {
	mut details := PfmoDetails{}
	mut current := node
	mut is_export := false
	if t.typ(node) == .export_default_declaration {
		if pfsc_flag(t, node, .declare_) {
			details.modifiers << 'declare'
		}
		details.modifiers << ['default', 'export']
		current = t.node(node, .declaration) or { return details }
	} else if t.typ(node) == .export_named_declaration {
		is_export = true
		current = t.node(node, .declaration) or { return details }
	}
	if current != node {
		details.decorators = t.list(current, .decorators) or { []int{} }
	}
	if pfsc_flag(t, current, .declare_) {
		details.modifiers << 'declare'
	}
	mut id := t.node(current, .id) or { -1 }
	match t.typ(current) {
		.ts_interface_declaration {
			details.selector = 'interface'
		}
		.ts_type_alias_declaration {
			details.selector = 'type'
			details.add_safety_semicolon_when_inline = true
		}
		.function_declaration, .ts_declare_function {
			details.selector = 'function'
			if pfsc_flag(t, current, .async) {
				details.modifiers << 'async'
			}
			if 'declare' in details.modifiers {
				details.add_safety_semicolon_when_inline = true
			}
		}
		.ts_module_declaration {
			details.should_partition_after_node = true
			details.module_block = t.node(current, .body) or { -1 }
			return details
		}
		.variable_declaration {
			declarator, function := pfmo_arrow_function_declarator(t, current, sort_arrow_functions) or {
				details.should_partition_after_node = true
				return details
			}
			id = t.node(declarator, .id) or { -1 }
			details.selector = 'function'
			details.modifiers << 'arrow'
			if pfsc_flag(t, function, .async) {
				details.modifiers << 'async'
			}
			details.add_safety_semicolon_when_inline = true
		}
		.ts_enum_declaration {
			details.selector = 'enum'
			details.is_hard = true
			if !use_experimental {
				details.dependencies = pfmo_hard_old_dependencies(t, current)
			}
		}
		.class_declaration {
			details.selector = 'class'
			details.should_partition_after_node = id < 0
			details.decorators = t.list(current, .decorators) or { []int{} }
			if details.decorators.len > 0 {
				details.modifiers << 'decorated'
			}
			details.is_hard = true
			if !use_experimental {
				details.dependencies = pfmo_hard_old_dependencies(t, current)
			}
		}
		else {
			details.should_partition_after_node = true
			return details
		}
	}
	if is_export {
		details.modifiers << 'export'
	}
	if id >= 0 {
		details.name = t.string_of(id, .name) or { '' }
	}
	return details
}

// pfmo_arrow_function_declarator ports computeArrowFunctionDeclarator: the only variable of a
// `const` whose value is an arrow function, and that function.
fn pfmo_arrow_function_declarator(t &estree.EsTree, declaration int, sort_arrow_functions bool) ?(int, int) {
	if !sort_arrow_functions || (t.string_of(declaration, .kind) or { '' }) != 'const'
		|| pfsc_flag(t, declaration, .declare_) {
		return none
	}
	declarations := t.list(declaration, .declarations) or { return none }
	if declarations.len != 1 {
		return none
	}
	id := t.node(declarations[0], .id) or { return none }
	init := t.node(declarations[0], .init) or { return none }
	if t.typ(id) != .identifier || t.typ(init) != .arrow_function_expression {
		return none
	}
	return declarations[0], init
}

// pfmo_split_groups_at_arrow_functions ports splitGroupsAtArrowFunctions: in a block with a class or
// an enum that runs, the arrow functions are not sorted, and they split the block.
fn pfmo_split_groups_at_arrow_functions(partitions [][]PfSortingNode, arrow_functions map[int]bool, non_declare_classes_or_enums map[int]bool, mut infos map[int]PfmoNode) [][]PfSortingNode {
	mut blocks_with_class_or_enum := map[int]bool{}
	mut next_block_id := 0
	for _, info in infos {
		if info.block_id >= next_block_id {
			next_block_id = info.block_id + 1
		}
	}
	for node, _ in non_declare_classes_or_enums {
		blocks_with_class_or_enum[infos[node].block_id] = true
	}
	mut to_remove := map[int]bool{}
	for node, _ in arrow_functions {
		if infos[node].block_id in blocks_with_class_or_enum {
			to_remove[node] = true
		}
	}
	if to_remove.len == 0 {
		return partitions
	}
	mut split_block_ids := map[int]int{}
	mut out := [][]PfSortingNode{}
	for partition in partitions {
		out << []PfSortingNode{}
		for sorting_node in partition {
			info := infos[sorting_node.node]
			original := info.block_id
			if sorting_node.node in to_remove {
				split_block_ids[original] = next_block_id
				next_block_id++
				out << []PfSortingNode{}
				continue
			}
			infos[sorting_node.node] = PfmoNode{
				...info
				block_id: split_block_ids[original] or { original }
			}
			out[out.len - 1] << PfSortingNode{
				...sorting_node
				partition_id: out.len
			}
		}
	}
	return out
}

// pfmo_overload_signature_groups ports computeOverloadSignatureGroups of sort-modules: the functions
// with the same name, when there are several.
fn pfmo_overload_signature_groups(t &estree.EsTree, partitions [][]PfSortingNode) []PfscOverloadGroup {
	mut function_names := []string{}
	mut by_name := map[string][]int{}
	mut implementations := map[int]bool{}
	for partition in partitions {
		for sorting_node in partition {
			mut current := sorting_node.node
			if t.typ(current) in [.export_default_declaration, .export_named_declaration] {
				current = t.node(current, .declaration) or { continue }
			}
			if t.typ(current) !in [.function_declaration, .ts_declare_function] {
				continue
			}
			if t.typ(current) == .function_declaration {
				implementations[sorting_node.node] = true
			}
			if sorting_node.name !in by_name {
				function_names << sorting_node.name
			}
			by_name[sorting_node.name] << sorting_node.node
		}
	}
	mut out := []PfscOverloadGroup{}
	for name in function_names {
		functions := by_name[name]
		if functions.len <= 1 {
			continue
		}
		mut implementation := functions.last()
		for function in functions {
			if function in implementations {
				implementation = function
				break
			}
		}
		out << PfscOverloadGroup{
			implementation:      implementation
			overload_signatures: functions.filter(it !in implementations)
		}
	}
	return out
}

// pfmo_populate_overload_signatures ports populateSortingNodeGroupsWithOverloadSignature: the overload
// signatures take the fields of their implementation (but addSafetySemicolonWhenInline,
// isEslintDisabled and node), which it gives for each of them.
fn pfmo_populate_overload_signatures(t &estree.EsTree, mut partitions [][]PfSortingNode, mut infos map[int]PfmoNode) map[int]int {
	mut implementation_of := map[int]int{}
	overload_groups := pfmo_overload_signature_groups(t, partitions)
	if overload_groups.len == 0 {
		return implementation_of
	}
	for p, partition in partitions {
		mut by_node := map[int]PfSortingNode{}
		for sorting_node in partition {
			by_node[sorting_node.node] = sorting_node
		}
		mut updated := []PfSortingNode{cap: partition.len}
		for sorting_node in partition {
			implementation := pfsc_overload_implementation(overload_groups, sorting_node.node) or {
				updated << sorting_node
				continue
			}
			implementation_node := by_node[implementation] or {
				updated << sorting_node
				continue
			}
			updated << PfSortingNode{
				...implementation_node
				node:                             sorting_node.node
				is_eslint_disabled:               sorting_node.is_eslint_disabled
				add_safety_semicolon_when_inline: sorting_node.add_safety_semicolon_when_inline
			}
			infos[sorting_node.node] = infos[implementation]
			implementation_of[sorting_node.node] = implementation
		}
		partitions[p] = updated
	}
	return implementation_of
}

// pfmo_limit_dependencies_to_blocks ports limitDependenciesToBlocks.
fn pfmo_limit_dependencies_to_blocks(nodes []PfSortingNode, infos map[int]PfmoNode, mut dependencies PfDependencies) {
	mut names_by_block := map[int]map[string]bool{}
	for sorting_node in nodes {
		names_by_block[infos[sorting_node.node].block_id][sorting_node.name] = true
	}
	for sorting_node in nodes {
		current := dependencies.deps_of(sorting_node.node)
		if current.len == 0 {
			continue
		}
		block_names := names_by_block[infos[sorting_node.node].block_id]
		dependencies.deps[sorting_node.node] = current.filter(it in block_names)
	}
}

// --- Dependencies --------------------------------------------------------------------------------

// pfmo_hard_dependencies ports computeDependenciesBySortingNode of sort-modules with the `hard`
// detection: what the classes and the enums read when they are evaluated.
fn (ctx &PfContext) pfmo_hard_dependencies(tree &ScopeTree, nodes []PfSortingNode, infos map[int]PfmoNode, emit_decorator_metadata bool) map[int][]int {
	t := ctx.t
	should_ignore_sorting_node := fn [infos] (sorting_node PfSortingNode) bool {
		return !infos[sorting_node.node].is_hard
	}
	should_ignore_identifier := fn [t, nodes, emit_decorator_metadata] (identifier int, referencing PfSortingNode) bool {
		if identifier < 0 {
			return false
		}
		if emit_decorator_metadata
			&& pfmo_is_in_decorator_metadata_type_position(t, nodes, identifier) {
			return false
		}
		if pfmo_is_type_reference_name(t, identifier) {
			return true
		}
		return !pfmo_is_in_relevant_class_context(t, identifier, referencing.node)
	}
	return ctx.pf_dependencies_by_sorting_node(tree, nodes, PfDependencyComputers{
		should_ignore_sorting_node: should_ignore_sorting_node
		should_ignore_identifier:   should_ignore_identifier
		additional:                 pfmo_additional_dependencies(t, tree, nodes)
	})
}

// pfmo_additional_dependencies ports buildAdditionalIdentifierDependenciesComputer: the nodes with the
// name of a property right after the identifier (`Namespace.name`, in a type too).
fn pfmo_additional_dependencies(t &estree.EsTree, tree &ScopeTree, nodes []PfSortingNode) fn (int, PfSortingNode) []PfSortingNode {
	return fn [t, tree, nodes] (reference int, referencing PfSortingNode) []PfSortingNode {
		identifier := pf_estree_identifier_at(t, node_start(tree.references[reference].identifier)) or {
			return []PfSortingNode{}
		}
		mut related := []string{}
		for member in pf_parent_nodes_with_types(t, identifier, referencing.node, [
			.member_expression,
		], true) {
			property := t.node(member, .property) or { continue }
			if t.typ(property) == .identifier {
				related << t.string_of(property, .name) or { '' }
			}
		}
		for qualified in pf_parent_nodes_with_types(t, identifier, referencing.node, [
			.ts_qualified_name,
		], true) {
			right := t.node(qualified, .right) or { continue }
			related << t.string_of(right, .name) or { '' }
		}
		if related.len == 0 {
			return []PfSortingNode{}
		}
		return nodes.filter(it.name in related)
	}
}

// pfmo_is_type_reference_name: the identifier is the `typeName` of a TSTypeReference.
fn pfmo_is_type_reference_name(t &estree.EsTree, identifier int) bool {
	parent := t.nodes[identifier].parent
	if parent < 0 || t.typ(parent) != .ts_type_reference {
		return false
	}
	name := t.node(parent, .type_name) or { return false }
	return name == identifier
}

// pfmo_is_in_relevant_class_context ports isInRelevantClassContext: none of the class members around
// the identifier runs later than the class.
fn pfmo_is_in_relevant_class_context(t &estree.EsTree, identifier int, max_parent int) bool {
	elements := pf_parent_nodes_with_types(t, identifier, max_parent, [
		.property_definition,
		.accessor_property,
		.method_definition,
	], false)
	return elements.all(pfmo_is_class_element_relevant(t, it, identifier))
}

// pfmo_is_class_element_relevant ports isClassElementRelevant.
fn pfmo_is_class_element_relevant(t &estree.EsTree, element int, identifier int) bool {
	if t.typ(element) != .method_definition && !pfmo_is_arrow_function_node(t, element) {
		return true
	}
	// isEvaluatedWithClassDefinition: the decorators and the key.
	mut evaluated := []int{}
	evaluated << t.list(element, .decorators) or { []int{} }
	if key := t.node(element, .key) {
		evaluated << key
	}
	if t.typ(element) == .method_definition {
		if function := t.node(element, .value) {
			for parameter in t.list(function, .params) or { []int{} } {
				evaluated << t.list(parameter, .decorators) or { []int{} }
			}
		}
	}
	start := t.nodes[identifier].start
	end := t.nodes[identifier].end
	if evaluated.any(t.nodes[it].start <= start && t.nodes[it].end >= end) {
		return true
	}
	return pfsc_flag(t, element, .static_)
		&& pfmo_searches_static_members(t, t.nodes[element].parent)
}

// pfmo_searches_static_members ports shouldSearchStaticMethodsAndFunctionProperties: the class body
// has a static block or a static property that is not an arrow function, which may call the others.
fn pfmo_searches_static_members(t &estree.EsTree, class_body int) bool {
	for element in t.list(class_body, .body) or { return false } {
		if t.typ(element) == .static_block {
			return true
		}
		if pfsc_flag(t, element, .static_)
			&& t.typ(element) in [.property_definition, .accessor_property]
			&& !pfmo_is_arrow_function_node(t, element) {
			return true
		}
	}
	return false
}

// pfmo_is_arrow_function_node ports isArrowFunctionNode: a property whose value is an arrow function.
fn pfmo_is_arrow_function_node(t &estree.EsTree, node int) bool {
	if t.typ(node) !in [.property_definition, .accessor_property] {
		return false
	}
	value := t.node(node, .value) or { return false }
	return t.typ(value) == .arrow_function_expression
}

// pfmo_is_in_decorator_metadata_type_position ports isIdentifierInDecoratorMetadataTypePosition: the
// type of something decorated, which emitDecoratorMetadata reads when the class is evaluated.
fn pfmo_is_in_decorator_metadata_type_position(t &estree.EsTree, nodes []PfSortingNode, identifier int) bool {
	if !pfmo_is_type_reference_name(t, identifier)
		|| pfmo_is_local_non_class_reference(t, nodes, identifier) {
		return false
	}
	host := pfmo_type_annotation_host(t, t.nodes[identifier].parent) or { return false }
	match t.typ(host) {
		.ts_abstract_property_definition, .property_definition, .accessor_property {
			return pfmo_is_decorated(t, host)
		}
		.function_expression {
			method := t.nodes[host].parent
			if method < 0 || t.typ(method) != .method_definition {
				return false
			}
			kind := t.string_of(method, .kind) or { '' }
			if kind == 'set' {
				return pfmo_is_decorated(t, method)
			}
			for parameter in t.list(host, .params) or { []int{} } {
				if pfmo_is_decorated(t, parameter) {
					return true
				}
			}
			if kind == 'constructor' {
				return pfmo_is_decorated(t, t.nodes[t.nodes[method].parent].parent)
			}
			return pfmo_is_decorated(t, method)
		}
		else {
			return false
		}
	}
}

fn pfmo_is_decorated(t &estree.EsTree, node int) bool {
	decorators := t.list(node, .decorators) or { return false }
	return decorators.len > 0
}

// pfmo_type_annotation_host ports computeTypeAnnotationHost: what the type annotation of the type
// reference is of, the function for a parameter.
fn pfmo_type_annotation_host(t &estree.EsTree, type_reference int) ?int {
	mut annotation := t.nodes[type_reference].parent
	if annotation < 0 {
		return none
	}
	if t.typ(annotation) == .ts_array_type {
		outer := t.nodes[annotation].parent
		if outer >= 0 && t.typ(outer) == .ts_type_annotation && t.nodes[outer].parent >= 0
			&& t.typ(t.nodes[outer].parent) == .rest_element {
			annotation = outer
		}
	}
	if t.typ(annotation) != .ts_type_annotation {
		return none
	}
	parents := pf_parent_nodes_with_types(t, annotation, -1, [.identifier, .object_pattern,
		.array_pattern, .rest_element, .assignment_pattern, .ts_parameter_property], true)
	host := if parents.len > 0 {
		t.nodes[parents.last()].parent
	} else {
		t.nodes[annotation].parent
	}
	if host < 0 {
		return none
	}
	return host
}

// pfmo_is_local_non_class_reference ports isLocalNonClassReference: the first sorting node with the
// name of the identifier is not a class.
fn pfmo_is_local_non_class_reference(t &estree.EsTree, nodes []PfSortingNode, identifier int) bool {
	name := t.string_of(identifier, .name) or { return false }
	for sorting_node in nodes {
		if sorting_node.name != name {
			continue
		}
		mut declaration := sorting_node.node
		if t.typ(declaration) == .export_named_declaration {
			declaration = t.node(declaration, .declaration) or { return true }
		}
		return t.typ(declaration) != .class_declaration
	}
	return false
}

// pfmo_hard_old_dependencies ports extractDependencies (the deprecated detection, used without
// useExperimentalDependencyDetection) of a class or an enum.
fn pfmo_hard_old_dependencies(t &estree.EsTree, declaration int) []string {
	mut searches_static_members := false
	if t.typ(declaration) == .class_declaration {
		if body := t.node(declaration, .body) {
			searches_static_members = pfmo_searches_static_members(t, body)
		}
	}
	mut dependencies := []string{}
	pfmo_old_check_node(t, declaration, PfmoOldDetection{
		is_soft:                 false
		searches_static_members: searches_static_members
	}, false, mut dependencies)
	return dependencies
}

// PfmoOldDetection is the DependencyDetection of computeDependencies of sort-modules.
struct PfmoOldDetection {
	is_soft                 bool
	searches_static_members bool
}

// pfmo_old_common_keys and pfmo_old_soft_keys are the properties checkNodesForCommonDependencies and
// checkNodesForSoftDependencies follow (`key` and `params` apart: an identifier there is not a
// dependency).
const pfmo_old_common_keys = [estree.Key.alternate, .argument, .arguments, .body, .callee, .consequent,
	.declarations, .decorators, .elements, .expression, .expressions, .init, .initializer, .left,
	.members, .object, .properties, .property, .right, .super_class, .test, .value]
const pfmo_old_soft_keys = [estree.Key.check_type, .constraint, .declaration, .element_types,
	.element_type, .extends_, .extends_type, .expr_name, .false_type, .id, .implements_, .index_type,
	.name, .object_type, .return_type, .true_type, .type_annotation, .type_arguments, .type_name,
	.type_parameters, .type_parameter, .types]

// pfmo_old_check_node ports checkNode of computeDependencies: the names of the identifiers under a
// node. With the `hard` detection, what the methods of a class do is left out.
fn pfmo_old_check_node(t &estree.EsTree, node int, detection PfmoOldDetection, ignore_next_identifier bool, mut dependencies []string) {
	if detection.is_soft {
		for key in pfmo_old_soft_keys {
			for child in pfsc_old_children(t, node, key) {
				pfmo_old_check_node(t, child, detection, false, mut dependencies)
			}
		}
		for key in [estree.Key.key, .params] {
			for child in pfsc_old_children(t, node, key) {
				pfmo_old_check_node(t, child, detection, true, mut dependencies)
			}
		}
		// The TSTypeParameter a TSMappedType still has, `typeParameter`: its name.
		if t.typ(node) == .ts_mapped_type {
			if key := t.node(node, .key) {
				dependencies << t.string_of(key, .name) or { '' }
			}
		}
	} else if (t.typ(node) == .method_definition || pfmo_is_arrow_function_node(t, node))
		&& (!pfsc_flag(t, node, .static_) || !detection.searches_static_members) {
		return
	}
	if !ignore_next_identifier && t.typ(node) == .identifier {
		dependencies << t.string_of(node, .name) or { '' }
	}
	if t.typ(node) == .ts_enum_declaration {
		// getEnumMembers
		if body := t.node(node, .body) {
			for member in t.list(body, .members) or { []int{} } {
				pfmo_old_check_node(t, member, detection, false, mut dependencies)
			}
		}
		return
	}
	for key in pfmo_old_common_keys {
		for child in pfsc_old_children(t, node, key) {
			pfmo_old_check_node(t, child, detection, false, mut dependencies)
		}
	}
}

// --- The `usage` type ----------------------------------------------------------------------------

// pfmo_has_usage: some `type` of the options is `usage`.
fn pfmo_has_usage(value json2.Any) bool {
	if value is map[string]json2.Any {
		for key, item in value {
			if key == 'type' && item is string && item.str() == 'usage' {
				return true
			}
			if pfmo_has_usage(item) {
				return true
			}
		}
	} else if value is []json2.Any {
		return value.any(pfmo_has_usage(it))
	}
	return false
}

// PfmoUsage is what buildOrderByNodeMaps of build-usage-comparator.ts gives: the places of the nodes
// as they are and sorted by all that they use, and those dependencies.
@[heap]
struct PfmoUsage {
mut:
	dependencies PfDependencies
	sorted       map[int]int
	unsorted     map[int]int
}

// pfmo_usage ports buildOrderByNodeMaps.
fn (ctx &PfContext) pfmo_usage(tree &ScopeTree, nodes []PfSortingNode, use_experimental bool, ignore_eslint_disabled bool) &PfmoUsage {
	mut usage := &PfmoUsage{}
	for sorting_node in nodes {
		usage.dependencies.names[sorting_node.node] = [sorting_node.name]
	}
	if use_experimental {
		usage.dependencies.pf_populate_dependencies(nodes, ctx.pf_dependencies_by_sorting_node(tree,
			nodes, PfDependencyComputers{
				additional: pfmo_additional_dependencies(ctx.t, tree, nodes)
			}))
	} else {
		for sorting_node in nodes {
			mut soft := []string{}
			pfmo_old_check_node(ctx.t, sorting_node.node, PfmoOldDetection{
				is_soft: true
			}, false, mut soft)
			usage.dependencies.deps[sorting_node.node] = soft.filter(it != sorting_node.name)
		}
	}
	for i, sorting_node in usage.dependencies.pf_sort_nodes_by_dependencies(nodes, ignore_eslint_disabled) {
		usage.sorted[sorting_node.node] = i
	}
	for i, sorting_node in nodes {
		usage.unsorted[sorting_node.node] = i
	}
	return usage
}

// pfmo_comparator_computer ports buildComparatorByOptionsComputer of sort-modules.
fn pfmo_comparator_computer(usage &PfmoUsage) PfComparatorComputer {
	return fn [usage] (options map[string]json2.Any) PfComparator {
		if pf_opt_string(options, 'type') != 'usage' {
			return pf_default_comparator_computer(options)
		}
		return PfComparator{
			cmp: fn [usage] (a &PfSortingNode, b &PfSortingNode) !int {
				return pfmo_compare_usage(usage, a.node, b.node)
			}
		}
	}
}

// pfmo_compare_usage ports the comparator of buildUsageComparator: 0 for two nodes that are in the
// order they are used in and that do not use each other.
fn pfmo_compare_usage(usage &PfmoUsage, a int, b int) int {
	sorted := usage.sorted[a] - usage.sorted[b]
	unsorted := usage.unsorted[a] - usage.unsorted[b]
	if (sorted < 0) != (unsorted < 0) || (sorted > 0) != (unsorted > 0) {
		return sorted
	}
	if usage.dependencies.pf_is_node_dependent_on_other_node(a, b)
		|| usage.dependencies.pf_is_node_dependent_on_other_node(b, a) {
		return sorted
	}
	return 0
}
