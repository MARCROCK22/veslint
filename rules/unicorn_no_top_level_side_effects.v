module rules

import estree
import json2
import time

// Port of the `unicorn/no-top-level-side-effects` rule of eslint-plugin-unicorn 81.0.2: what changes the
// global state, and with `checkUnknownCalls` any call, while a module with exports is evaluated.

const untse_messages = {
	'no-top-level-side-effects': 'This invocation may cause side effects when the module is imported.'
	'global-mutation':           'Do not modify global state when the module is imported.'
}

// untse_pure_exports is knownPureExports; those of the files of lodash are in untse_known_pure_exports.
const untse_pure_exports = {
	'react':                    ['memo', 'forwardRef', 'lazy', 'createContext', 'createRef',
		'createElement', 'cloneElement', 'isValidElement']
	'vue':                      ['defineComponent']
	'eslint/config':            ['defineConfig', 'globalIgnores']
	'@eslint/config-helpers':   ['defineConfig', 'globalIgnores', 'convertIgnorePatternToMinimatch']
	'@stylistic/eslint-plugin': ['configs.customize']
	'stylelint':                ['createPlugin']
	'vite':                     ['defineConfig']
	'vitest/config':            ['defineConfig', 'defineProject']
	'@playwright/test':         ['defineConfig']
	'playwright/test':          ['defineConfig']
	'cypress':                  ['defineConfig']
	'rollup':                   ['defineConfig']
	'rolldown':                 ['defineConfig']
	'tsdown':                   ['defineConfig']
	'astro/config':             ['defineConfig']
	'vitepress':                ['defineConfig']
	'@rsbuild/core':            ['defineConfig']
	'@rslib/core':              ['defineConfig']
	'@rspack/cli':              ['defineConfig']
	'drizzle-kit':              ['defineConfig']
	'unocss':                   ['defineConfig']
	'@pandacss/dev':            ['defineConfig']
	'nuxt/config':              ['defineNuxtConfig']
	'memoize':                  ['default']
	'debounce':                 ['default']
	'onetime':                  ['default']
	'p-memoize':                ['default']
	'p-debounce':               ['default', 'promise', 'default.promise']
	'throttleit':               ['default']
	'p-limit':                  ['default', 'limitFunction']
	'node:util':                ['promisify', 'callbackify']
	'lodash':                   ['debounce', 'throttle', 'memoize', 'once']
	'lodash-es':                ['debounce', 'throttle', 'memoize', 'once']
}

const untse_mutating_methods = {
	'Object':  ['assign', 'defineProperty', 'defineProperties', 'freeze', 'seal', 'preventExtensions',
		'setPrototypeOf']
	'Reflect': ['defineProperty', 'deleteProperty', 'set', 'preventExtensions', 'setPrototypeOf']
}

const untse_invocations = [estree.NodeType.call_expression, .new_expression,
	.tagged_template_expression, .import_expression]

struct UntseOptions {
	allow               map[string][]string
	check_unknown_calls bool
}

fn untse_options(options []json2.Any) !UntseOptions {
	o := option_object(unicorn_no_top_level_side_effects, options, ['allow', 'checkUnknownCalls'])!
	mut allow := map[string][]string{}
	if value := o.values['allow'] {
		if value !is map[string]json2.Any {
			return error('option `allow` of `${o.rule}` must be an object')
		}
		sources := OptionObject{
			rule:   o.rule
			values: value.as_map()
		}
		for source, _ in sources.values {
			allow[source] = sources.string_list(source)!
		}
	}
	return UntseOptions{
		allow:               allow
		check_unknown_calls: o.bool_value('checkUnknownCalls')!
	}
}

// untse_known_pure_exports are the names each module exports whose calls have no side effects.
fn untse_known_pure_exports(allow map[string][]string) map[string][]string {
	mut pure := untse_pure_exports.clone()
	for source in ['lodash', 'lodash-es'] {
		for method in ['debounce', 'throttle', 'memoize', 'once'] {
			for extension in ['', '.js'] {
				pure['${source}/${method}${extension}'] = ['default']
			}
		}
	}
	for source, names_of_source in allow {
		mut all := (pure[source] or { []string{} }).clone()
		all << names_of_source
		pure[source] = all
	}
	return pure
}

// UntseContext is what the functions of the rule share while they look at a file.
struct UntseContext {
	root   C.vt_node
	t      &estree.EsTree
	tokens &SourceTokens
	pure   map[string][]string
}

fn (mut c Checker) lint_unicorn_no_top_level_side_effects(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	if c.is_svelte() || c.src.starts_with('#!') || !c.untse_has_runtime_export(root, t) {
		return findings
	}
	opts := untse_options(c.rule_options(unicorn_no_top_level_side_effects))!
	ctx := UntseContext{
		root:   root
		t:      t
		tokens: c.un_tokens(t)
		pure:   if opts.check_unknown_calls {
			untse_known_pure_exports(opts.allow)
		} else {
			map[string][]string{}
		}
	}
	setup_start, setup_end := c.untse_script_setup()
	mut reported := map[int]bool{}
	for step in t.steps() {
		node := step.node
		typ := t.typ(node)
		is_invocation := typ in untse_invocations
		if step.leave {
			if !opts.check_unknown_calls || !is_invocation {
				continue
			}
		} else if typ !in [.assignment_expression, .for_in_statement, .for_of_statement,
			.update_expression, .unary_expression, .call_expression] {
			continue
		}
		if (setup_start <= t.nodes[node].start && t.nodes[node].end <= setup_end)
			|| !untse_is_module_evaluation(t, node) {
			continue
		}
		stats.checked++
		mut target := node
		if step.leave {
			if node in reported || c.untse_is_trusted(ctx, node) {
				continue
			}
		} else {
			if !c.untse_is_global_mutation(root, t, node) {
				continue
			}
			if typ in [.for_in_statement, .for_of_statement] {
				target = unclasses_child(t, node, .left)
			}
		}
		reported[target] = true
		mut parent := t.nodes[target].parent
		for parent >= 0 {
			if t.typ(parent) in untse_invocations {
				reported[parent] = true
			}
			parent = t.nodes[parent].parent
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, target)
			message_id: if step.leave { 'no-top-level-side-effects' } else { 'global-mutation' }
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// untse_script_setup ports getScriptSetupRange: the first `<script setup>` of a .vue file, an empty
// range that holds nothing without one.
fn (c &Checker) untse_script_setup() (int, int) {
	if c.is_vue() {
		doc := c.vue.doc
		for element in doc.top_elements('script') {
			if doc.has_plain_attribute(element, 'setup') {
				return doc.nodes[element].start, doc.nodes[element].end
			}
		}
	}
	return 0, -1
}

// untse_is_type_only_reference ports isTypeOnlyReference.
fn (mut c Checker) untse_is_type_only_reference(root C.vt_node, t &estree.EsTree, node int) bool {
	v := c.unb_find_variable(root, t, node)
	if v < 0 {
		return false
	}
	variable := c.scope_tree(root).variables[v]
	if !variable.is_value_variable() {
		return true
	}
	for def in variable.defs {
		if !c.unc_is_type_only_definition(t, def) {
			return false
		}
	}
	return variable.defs.len > 0
}

// untse_has_runtime_export: a statement of the Program exports something that is still there in
// JavaScript (isExportDeclaration).
fn (mut c Checker) untse_has_runtime_export(root C.vt_node, t &estree.EsTree) bool {
	for statement in unclasses_list(t, t.root, .body) {
		typ := t.typ(statement)
		if typ !in [.export_all_declaration, .export_default_declaration, .export_named_declaration]
			|| unclasses_text(t, statement, .export_kind) == 'type' {
			continue
		}
		declaration := unclasses_child(t, statement, .declaration)
		if declaration >= 0 && (t.typ(declaration) == .ts_interface_declaration
			|| unclasses_flag(t, declaration, .declare_)
			|| (typ == .export_default_declaration
				&& c.untse_is_type_only_reference(root, t, declaration))) {
			continue
		}
		if typ != .export_named_declaration || declaration >= 0 {
			return true
		}
		has_source := unclasses_child(t, statement, .source) >= 0
		specifiers := unclasses_list(t, statement, .specifiers)
		if specifiers.len == 0 {
			if has_source {
				return true
			}
			continue
		}
		for specifier in specifiers {
			if unclasses_text(t, specifier, .export_kind) != 'type' && (has_source
				|| !c.untse_is_type_only_reference(root, t, unclasses_child(t, specifier, .local))) {
				return true
			}
		}
	}
	return false
}

// untse_is_module_evaluation ports isModuleEvaluation: the node is in no function nor in the value of
// an instance field.
fn untse_is_module_evaluation(t &estree.EsTree, node int) bool {
	mut current := node
	for {
		parent := t.nodes[current].parent
		if parent < 0 {
			return true
		}
		if unb_is_function(t, parent) {
			return false
		}
		if t.typ(parent) in [.property_definition, .accessor_property]
			&& unclasses_child(t, parent, .value) == current && !unclasses_flag(t, parent, .static_) {
			return false
		}
		current = parent
	}
	return true
}

// untse_is_global_target ports isGlobalMutationTarget: a global variable, or something in it.
fn (mut c Checker) untse_is_global_target(root C.vt_node, t &estree.EsTree, target int) bool {
	mut node := unb_unwrap_chain_and_ts(t, target)
	for un_is_type(t, node, .member_expression) {
		node = unb_unwrap_chain_and_ts(t, unclasses_child(t, node, .object))
	}
	return c.untse_is_global(root, t, node)
}

// untse_is_global ports sourceCode.isGlobalReference.
fn (mut c Checker) untse_is_global(root C.vt_node, t &estree.EsTree, node int) bool {
	if !un_is_type(t, node, .identifier) {
		return false
	}
	return c.es_is_global_reference(root, t.ts_node(node) or { return false })
}

// untse_member_name is the name of the property of a member expression, none for a computed one that is
// not a string.
fn untse_member_name(t &estree.EsTree, node int) ?string {
	property := unclasses_child(t, node, .property)
	if unclasses_flag(t, node, .computed) {
		return un_static_string_value(t, property)
	}
	return t.string_of(property, .name)
}

// untse_is_global_mutation ports isGlobalMutation.
fn (mut c Checker) untse_is_global_mutation(root C.vt_node, t &estree.EsTree, node int) bool {
	match t.typ(node) {
		.assignment_expression, .for_in_statement, .for_of_statement {
			for target in unc_assignment_targets(t, unclasses_child(t, node, .left)) {
				if c.untse_is_global_target(root, t, target) {
					return true
				}
			}
			return false
		}
		.update_expression {
			return c.untse_is_global_target(root, t, unclasses_child(t, node, .argument))
		}
		.unary_expression {
			return unclasses_text(t, node, .operator) == 'delete'
				&& c.untse_is_global_target(root, t, unclasses_child(t, node, .argument))
		}
		.call_expression {}
		else {
			return false
		}
	}
	arguments := unclasses_list(t, node, .arguments)
	callee := unb_unwrap_chain_and_ts(t, unclasses_child(t, node, .callee))
	if arguments.len == 0 || !un_is_type(t, callee, .member_expression) {
		return false
	}
	receiver := unb_unwrap_chain_and_ts(t, unclasses_child(t, callee, .object))
	if !un_is_type(t, receiver, .identifier) {
		return false
	}
	name := unclasses_text(t, receiver, .name)
	method := untse_member_name(t, callee) or { return false }
	// An explicit receiver can get the write instead of the target.
	if name == 'Reflect' && method == 'set' && (arguments.len != 3
		|| arguments.any(t.typ(it) == .spread_element)) {
		return false
	}
	return method in (untse_mutating_methods[name] or { return false })
		&& c.untse_is_global(root, t, receiver) && c.untse_is_global_target(root, t, arguments[0])
}

// untse_is_pure_import ports isKnownPureImport: the name is an import, and what `path` reaches in it is
// a function without side effects.
fn (mut c Checker) untse_is_pure_import(ctx UntseContext, node int, path string) bool {
	t := ctx.t
	v := c.unb_find_variable(ctx.root, t, node)
	if v < 0 {
		return false
	}
	for def in c.scope_tree(ctx.root).variables[v].defs {
		if def.kind != .import_binding {
			continue
		}
		name := c.es_index_of(t, def.name) or { continue }
		specifier := t.nodes[name].parent
		if !unclasses_type_in(t, specifier, [.import_specifier, .import_default_specifier,
			.import_namespace_specifier]) || unc_is_type_import_specifier(t, specifier) {
			continue
		}
		source := unclasses_child(t, t.nodes[specifier].parent, .source)
		exports := ctx.pure[un_static_string_value(t, source) or { continue }] or { continue }
		if t.typ(specifier) == .import_specifier {
			imported := unclasses_child(t, specifier, .imported)
			export_name := untse_key_name(t, imported)
			if export_name != 'default' {
				reached := if path == '' { export_name } else { '${export_name}.${path}' }
				if reached in exports {
					return true
				}
				continue
			}
		}
		if path == '' {
			if t.typ(specifier) != .import_namespace_specifier && 'default' in exports {
				return true
			}
		} else if path in exports {
			return true
		}
	}
	return false
}

// untse_key_name is `key.name ?? key.value`.
fn untse_key_name(t &estree.EsTree, key int) string {
	return if un_is_type(t, key, .identifier) {
		unclasses_text(t, key, .name)
	} else {
		un_static_string_value(t, key) or { '' }
	}
}

// untse_is_pure_call ports isKnownPureCall.
fn (mut c Checker) untse_is_pure_call(ctx UntseContext, node int) bool {
	t := ctx.t
	if t.typ(node) != .call_expression {
		return false
	}
	mut reference := unb_unwrap_chain_and_ts(t, unclasses_child(t, node, .callee))
	mut members := []string{}
	for un_is_type(t, reference, .member_expression) {
		member := untse_member_name(t, reference) or { return false }
		members << member
		reference = unb_unwrap_chain_and_ts(t, unclasses_child(t, reference, .object))
	}
	if !un_is_type(t, reference, .identifier) {
		return false
	}
	if c.untse_is_pure_import(ctx, reference, members.reverse().join('.')) {
		return true
	}
	v := c.unb_find_variable(ctx.root, t, reference)
	if members.len > 0 || v < 0 {
		return false
	}
	name := unclasses_text(t, reference, .name)
	// `const {method} = imported;`
	for def in c.scope_tree(ctx.root).variables[v].defs {
		if def.kind != .variable || def.parent_kind != 'const' {
			continue
		}
		mut declarator := c.es_index_of(t, def.name) or { continue }
		for declarator >= 0 && t.typ(declarator) != .variable_declarator {
			declarator = t.nodes[declarator].parent
		}
		pattern := unclasses_child(t, declarator, .id)
		if !un_is_type(t, pattern, .object_pattern) {
			continue
		}
		for property in unclasses_list(t, pattern, .properties) {
			value := unclasses_child(t, property, .value)
			if t.typ(property) != .property || unclasses_flag(t, property, .computed)
				|| !un_is_type(t, value, .identifier) || unclasses_text(t, value, .name) != name {
				continue
			}
			init := unb_unwrap_chain_and_ts(t, unclasses_child(t, declarator, .init))
			if c.untse_is_pure_import(ctx, init, untse_key_name(t, unclasses_child(t, property, .key))) {
				return true
			}
			break
		}
	}
	return false
}

// untse_is_pure_annotated ports isPureAnnotatedCall: `/* @__PURE__ */` before the call, its chain or
// its TypeScript wrappers.
fn (c &Checker) untse_is_pure_annotated(ctx UntseContext, node int) bool {
	t := ctx.t
	if t.typ(node) !in [.call_expression, .new_expression] {
		return false
	}
	for expression in [node, unb_outermost_chain_and_ts(t, node)] {
		parentheses := c.un_parentheses(t, ctx.tokens, expression)
		mut offset := t.nodes[expression].start
		for {
			token := ctx.tokens.before(offset, true) or { break }
			if token.kind == .block_comment {
				value := c.unb_comment_value(token)
				if value.contains('#__PURE__') || value.contains('@__PURE__') {
					return true
				}
			} else if token.kind != .line_comment && !parentheses.any(it.start == token.start) {
				break
			}
			offset = token.start
		}
	}
	return false
}

// untse_is_trusted ports isTrustedInvocation.
fn (mut c Checker) untse_is_trusted(ctx UntseContext, node int) bool {
	t := ctx.t
	if c.untse_is_pure_annotated(ctx, node) || c.untse_is_pure_call(ctx, node) {
		return true
	}
	mut child := node
	mut parent := t.nodes[node].parent
	for parent >= 0 {
		if (t.typ(parent) !in [.for_in_statement, .for_of_statement]
			&& c.untse_is_global_mutation(ctx.root, t, parent))
			|| (unclasses_child(t, parent, .callee) == child
				&& c.untse_is_pure_annotated(ctx, parent)) {
			return true
		}
		child = parent
		parent = t.nodes[parent].parent
	}
	return false
}
