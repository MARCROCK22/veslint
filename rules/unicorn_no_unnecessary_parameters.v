module rules

import estree
import json2
import time

// Port of the `unicorn/no-unnecessary-parameters` rule of eslint-plugin-unicorn 81.0.2, with its
// option. In a TypeScript file its fixes are always suggestions (needsTypeReview).

const unparams_messages = {
	'same-value':       'Parameter `{{name}}` receives the same value at every call.'
	'always-default':   'Parameter `{{name}}` always receives its default value.'
	'always-undefined': 'Parameter `{{name}}` is always `undefined`.'
	'remove-parameter': 'Remove parameter `{{name}}` and its arguments (requires type review).'
}

fn unparams_options(options []json2.Any) !int {
	return unfunctions_integer_option(unicorn_no_unnecessary_parameters, options,
		'minimumCallCount', 1, 2)!
}

// UnparamsValue is what getValue gives: a variable, or a primitive when `variable` is -1. `node` is -1
// for the `undefined` of an argument that is not there.
struct UnparamsValue {
	value    JsValue = JsValue{
		kind: .undefined_
	}
	variable int = -1
	node     int = -1
}

fn (v UnparamsValue) is_undefined() bool {
	return v.variable < 0 && v.value.kind == .undefined_
}

fn (v UnparamsValue) same(other UnparamsValue) bool {
	return v.variable == other.variable
		&& (v.variable >= 0 || unfunctions_object_is(v.value, other.value))
}

// UnparamsParameter is a parameter, or a property of the object pattern of one (`parameter`).
struct UnparamsParameter {
	node          int
	identifier    int
	variable      int
	index         int
	default_node  int = -1
	property_name string
	parameter     int = -1
}

// UnparamsArgument is what a call gives to a parameter: `node` is -1 if it gives nothing.
struct UnparamsArgument {
	node       int
	forwarding bool // a recursive call that passes the parameter on
	value      ?UnparamsValue
}

struct UnparamsResult {
	message_id string
	value      ?UnparamsValue
	arguments  []UnparamsArgument
}

struct UnparamsCtx {
	root   C.vt_node
	t      &estree.EsTree
	tokens &SourceTokens
	tree   &ScopeTree
}

fn (mut c Checker) lint_unicorn_no_unnecessary_parameters(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	minimum := unparams_options(c.rule_options(unicorn_no_unnecessary_parameters))!
	t := c.es_tree(root, abs_path) or { return findings }
	x := &UnparamsCtx{
		root:   root
		t:      t
		tokens: c.un_tokens(t)
		tree:   c.scope_tree(root)
	}
	for target in c.unfunctions_local_calls(root, t) {
		stats.checked++
		node := target.node
		if (t.list(node, .params) or { []int{} }).any(unfunctions_decorated(t, it))
			|| c.unfunctions_uses_arguments(root, t, node, true)
			|| target.calls.filter(!unfunctions_is_inside(t, it, node)).len < minimum {
			continue
		}
		mut predicates := []string{}
		mut predicates_read := false
		for parameter in c.unparams_parameters(x, node) {
			if parameter.variable < 0 {
				continue
			}
			arguments := c.unparams_arguments(x, target, parameter) or { continue }
			result := c.unparams_result(x, parameter, arguments) or { continue }
			name := t.string_of(parameter.identifier, .name) or { '' }
			// Its types are only asked for a parameter that would be reported.
			if parameter.parameter < 0 {
				if !predicates_read {
					predicates = c.unparams_predicate_parameters(t, node, abs_path, mut stats)!
					predicates_read = true
				}
				if name in predicates {
					continue
				}
			}
			mut suggestions := []Suggestion{}
			fixes := c.unparams_fixes(x, parameter, result, target)
			if fixes.len > 0 {
				has_fix, fix := c.merge_fixes(fixes)!
				if has_fix {
					suggestions << Suggestion{
						message_id: 'remove-parameter'
						data:       {
							'name': name
						}
						fix:        fix
					}
				}
			}
			findings << Finding{
				stmt:        c.es_tree_position(t, parameter.identifier)
				message_id:  result.message_id
				data:        {
					'name': name
				}
				suggestions: suggestions
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unparams_value ports getValue: none for what is not known to be the same at every call.
fn (mut c Checker) unparams_value(x &UnparamsCtx, from int) ?UnparamsValue {
	if from < 0 {
		return UnparamsValue{}
	}
	t := x.t
	node := un_unwrap_ts_expression(t, from)
	if value := un_primitive_literal_value(t, node) {
		return UnparamsValue{
			value: value
			node:  node
		}
	}
	if t.typ(node) == .unary_expression {
		argument := un_unwrap_ts_expression(t, t.node(node, .argument)?)
		if t.typ(argument) == .literal && (t.string_of(node, .operator) or { '' }) == 'void' {
			value := t.get(argument, .value)
			if value is f64 && value == 0 {
				return UnparamsValue{
					node: node
				}
			}
		}
		return none
	}
	if t.typ(node) != .identifier {
		return none
	}
	v := c.unb_find_variable(x.root, t, node)
	if v < 0 || unb_has_write_after_initialization(x.tree, v) {
		return none
	}
	variable := x.tree.variables[v]
	if variable.defs.len == 0 {
		if variable.name == 'undefined' {
			return UnparamsValue{
				node: node
			}
		}
		// `writeable` is only something else than undefined in the globals ESLint knows.
		if (variable.lib || variable.eslint_implicit_global_setting != ''
			|| variable.eslint_explicit_global) && !variable.writeable {
			return UnparamsValue{
				variable: v
				node:     node
			}
		}
		return none
	}
	if variable.defs.len != 1 {
		return none
	}
	definition := variable.defs[0]
	if definition.kind !in [.variable, .function_name, .class_name, .parameter, .catch_clause] {
		return none
	}
	if owner := c.es_index_of(t, definition.node) {
		parent := t.nodes[owner].parent
		if (t.flag(owner, .declare_) or { false }) || t.typ(owner) == .ts_declare_function
			|| (definition.kind == .variable && parent >= 0 && (t.flag(parent, .declare_) or { false })) {
			return none
		}
	}
	return UnparamsValue{
		variable: v
		node:     node
	}
}

// unparams_property_name ports getPropertyName.
fn unparams_property_name(t &estree.EsTree, property int) ?string {
	if t.typ(property) != .property {
		return none
	}
	key := t.node(property, .key)?
	if t.typ(key) == .identifier && !(t.flag(property, .computed) or { false }) {
		return t.string_of(key, .name)
	}
	if t.typ(key) == .literal {
		value := t.get(key, .value)
		if value is f64 {
			return js_number_to_string(value)
		}
	}
	return un_static_string_value(t, key)
}

// unparams_properties ports getProperties: the properties of an object or of its pattern by their names,
// none if one of them is not a plain property with a known name.
fn unparams_properties(t &estree.EsTree, node int) ?map[string]int {
	mut properties := map[string]int{}
	for property in t.list(node, .properties) or { []int{} } {
		if t.typ(property) == .rest_element && t.typ(node) == .object_pattern {
			continue
		}
		name := unparams_property_name(t, property)?
		if name == '__proto__' || name in properties || (t.flag(property, .method) or { false })
			|| (t.string_of(property, .kind) or { '' }) != 'init' {
			return none
		}
		properties[name] = property
	}
	return properties
}

// unparams_parameter_name is the name of a parameter that is an identifier, '' for another one.
fn unparams_parameter_name(t &estree.EsTree, parameters []int, index int) string {
	if index < 0 || index >= parameters.len {
		return ''
	}
	parameter := parameters[index]
	pattern := if t.typ(parameter) == .assignment_pattern {
		t.node(parameter, .left) or { return '' }
	} else {
		parameter
	}
	return if t.typ(pattern) == .identifier { t.string_of(pattern, .name) or { '' } } else { '' }
}

// unparams_predicate_parameters ports getPredicateParameterNames: the parameters a type predicate of the
// function is about, its own or one of the type it is given.
fn (mut c Checker) unparams_predicate_parameters(t &estree.EsTree, function int, abs_path string, mut stats Stats) ![]string {
	mut found := []string{}
	mut written := false
	if annotation := t.node(function, .return_type) {
		written = true
		returned := t.node(annotation, .type_annotation) or { -1 }
		if un_is_type(t, returned, .ts_type_predicate) {
			found << t.string_of(t.node(returned, .parameter_name) or { -1 }, .name) or { '' }
		}
	}
	if !c.scope_setup.type_information {
		return found
	}
	typ := c.unb_type_of(t, function, abs_path, mut stats) or { return found }
	ts := t.ts_node(function) or { return found }
	handle := c.nodes.handle(node_key(ts)) or { return found }
	parameters := t.list(function, .params) or { []int{} }
	if !written {
		signature := c.client.signature_from_declaration(c.snapshot, c.project, handle)!
		if signature.id != 0 {
			// The index of an inferred predicate counts `this`.
			predicate := c.type_predicate(signature.id)!
			if predicate.found {
				found << unparams_parameter_name(t, parameters, predicate.parameter_index)
			}
		}
	}
	mut signatures := c.signatures_of(typ, signature_kind_call)!.clone()
	parent := t.nodes[function].parent
	if t.typ(function) == .arrow_function_expression || (t.typ(function) == .function_expression
		&& !un_is_type(t, parent, .method_definition)
		&& !(t.flag(parent, .method) or { false })) {
		contextual := c.contextual_type(ts)!
		if !contextual.is_null() {
			signatures << c.signatures_of(contextual, signature_kind_call)!
		}
	}
	without_this := parameters.filter(!upsp_is_identifier_named(t, it, 'this'))
	for signature in signatures {
		if signature.declaration == handle {
			continue
		}
		predicate := c.type_predicate(signature.id)!
		// `this is T` has the index -1.
		if predicate.found {
			found << unparams_parameter_name(t, without_this, predicate.parameter_index)
		}
	}
	return found
}

// unparams_parameters ports getParameters, without the type predicates.
fn (mut c Checker) unparams_parameters(x &UnparamsCtx, function int) []UnparamsParameter {
	t := x.t
	mut found := []UnparamsParameter{}
	mut index := -1
	for parameter in t.list(function, .params) or { []int{} } {
		if upsp_is_identifier_named(t, parameter, 'this') {
			continue
		}
		index++
		has_default := t.typ(parameter) == .assignment_pattern
		pattern := if has_default { t.node(parameter, .left) or { continue } } else { parameter }
		default_node := if has_default { t.node(parameter, .right) or { -1 } } else { -1 }
		if t.typ(pattern) == .identifier {
			found << UnparamsParameter{
				node:         parameter
				identifier:   pattern
				variable:     c.unb_find_variable(x.root, t, pattern)
				index:        index
				default_node: default_node
			}
			continue
		}
		if t.typ(pattern) != .object_pattern
			|| (default_node >= 0 && (t.typ(default_node) != .object_expression
				|| (t.list(default_node, .properties) or { []int{} }).len > 0)) {
			continue
		}
		properties := unparams_properties(t, pattern) or { continue }
		for property_name, property in properties {
			value := t.node(property, .value) or { continue }
			is_default := t.typ(value) == .assignment_pattern
			identifier := if is_default { t.node(value, .left) or { continue } } else { value }
			if t.typ(identifier) != .identifier {
				continue
			}
			found << UnparamsParameter{
				node:          property
				identifier:    identifier
				variable:      c.unb_find_variable(x.root, t, identifier)
				index:         index
				default_node:  if is_default { t.node(value, .right) or { -1 } } else { -1 }
				property_name: property_name
				parameter:     parameter
			}
		}
	}
	return found
}

// unparams_arguments ports getArguments: what each call gives to the parameter.
fn (mut c Checker) unparams_arguments(x &UnparamsCtx, target UnfunctionsTarget, parameter UnparamsParameter) ?[]UnparamsArgument {
	t := x.t
	mut found := []UnparamsArgument{}
	for call in target.calls {
		arguments := t.list(call, .arguments) or { []int{} }
		for i, argument in arguments {
			if i <= parameter.index && t.typ(argument) == .spread_element {
				return none
			}
		}
		argument := if parameter.index < arguments.len { arguments[parameter.index] } else { -1 }
		unwrapped := if argument >= 0 { un_unwrap_ts_expression(t, argument) } else { -1 }
		if parameter.parameter >= 0 {
			mut object := unwrapped
			if t.typ(parameter.parameter) == .assignment_pattern {
				is_undefined := if object < 0 {
					true
				} else if value := c.unparams_value(x, object) {
					value.is_undefined()
				} else {
					false
				}
				if is_undefined {
					object = t.node(parameter.parameter, .right) or { -1 }
				}
			}
			if !un_is_type(t, object, .object_expression) {
				return none
			}
			properties := unparams_properties(t, object)?
			property := properties[parameter.property_name] or { -1 }
			// A property that is not there can still come from Object.prototype.
			if property < 0 && stv_in_object_prototype(parameter.property_name) {
				return none
			}
			found << UnparamsArgument{
				node:  property
				value: c.unparams_value(x, if property < 0 {
					-1
				} else {
					t.node(property, .value) or { -1 }
				})
			}
			continue
		}
		if un_is_type(t, unwrapped, .identifier) && unfunctions_is_inside(t, call, target.node)
			&& c.unb_find_variable(x.root, t, unwrapped) == parameter.variable {
			if unb_has_write_after_initialization(x.tree, parameter.variable) {
				return none
			}
			found << UnparamsArgument{
				node:       argument
				forwarding: true
			}
			continue
		}
		found << UnparamsArgument{
			node:  argument
			value: c.unparams_value(x, argument)
		}
	}
	return found
}

// unparams_is_outer_binding ports isOuterBinding: the variable is the one its name gives outside the
// function of the parameter.
fn (mut c Checker) unparams_is_outer_binding(x &UnparamsCtx, v int, parameter UnparamsParameter) bool {
	upper := x.tree.scopes[c.unb_scope_of(x.root, x.t, parameter.identifier)].upper
	return upper >= 0 && x.tree.find_variable(upper, x.tree.variables[v].name, -1) == v
}

// unparams_result ports getParameterValue.
fn (mut c Checker) unparams_result(x &UnparamsCtx, parameter UnparamsParameter, arguments []UnparamsArgument) ?UnparamsResult {
	mut incoming := []UnparamsValue{}
	for argument in arguments {
		if !argument.forwarding {
			incoming << argument.value?
		}
	}
	default_value := c.unparams_value(x, parameter.default_node)
	if incoming.all(it.is_undefined()) {
		if incoming.len < arguments.len {
			value := default_value?
			if value.variable >= 0 && !c.unparams_is_outer_binding(x, value.variable, parameter) {
				return none
			}
		}
		return UnparamsResult{
			message_id: if parameter.default_node >= 0 {
				'always-default'
			} else {
				'always-undefined'
			}
			value:      default_value
			arguments:  arguments
		}
	}
	mut value := UnparamsValue{}
	for i, argument in incoming {
		given := if argument.is_undefined() { default_value? } else { argument }
		if i == 0 {
			value = given
		} else if !value.same(given) {
			return none
		}
	}
	if value.variable >= 0 && !c.unparams_is_outer_binding(x, value.variable, parameter) {
		return none
	}
	mut is_default := false
	if parameter.default_node >= 0 {
		if own := default_value {
			is_default = value.same(own)
		}
	}
	return UnparamsResult{
		message_id: if is_default { 'always-default' } else { 'same-value' }
		value:      value
		arguments:  arguments
	}
}

// UnparamsRemoval is a range to remove, or to replace with `()`.
struct UnparamsRemoval {
	start       int
	end         int
	replacement string
}

// unparams_parameter_removal ports getParameterRemoval.
fn (c &Checker) unparams_parameter_removal(x &UnparamsCtx, function int, node int) ?UnparamsRemoval {
	t := x.t
	mut start := t.nodes[node].start
	mut end := t.nodes[node].end
	after := x.tokens.after(end, false)?
	parameters := t.list(function, .params)?
	if t.typ(function) == .arrow_function_expression && parameters.len == 1
		&& c.token_is(after, '=>') {
		return UnparamsRemoval{start, end, '()'}
	}
	index := parameters.index(node)
	if index < parameters.len - 1 {
		end = x.tokens.after(after.end, true)?.start
	} else if index > 0 {
		start = x.tokens.before(start, false)?.start
	} else if c.token_is(after, ',') {
		end = after.end
	}
	return UnparamsRemoval{start, end, ''}
}

// unparams_local_default ports getLocalDefault: the declaration that replaces a last parameter whose
// default value is another parameter.
fn (mut c Checker) unparams_local_default(x &UnparamsCtx, parameter UnparamsParameter, function int, arguments []UnparamsArgument) ?string {
	t := x.t
	if parameter.default_node < 0 || parameter.parameter >= 0 {
		return none
	}
	default_node := un_unwrap_ts_expression(t, parameter.default_node)
	name := t.string_of(parameter.identifier, .name)?
	parameters := t.list(function, .params)?
	body := t.node(function, .body)?
	if t.typ(default_node) != .identifier || name in ix_reserved_words
		|| (t.flag(function, .async) or { false }) || (t.flag(function, .generator) or { false })
		|| parameters.last() != parameter.node || arguments.any(it.forwarding)
		|| (t.typ(body) != .block_statement
			&& arguments.any(it.node >= 0 && unfunctions_is_inside(t, it.node, body)))
		|| x.tree.variables[parameter.variable].defs.len != 1 {
		return none
	}
	v := c.unb_find_variable(x.root, t, default_node)
	if v < 0 || v == parameter.variable || x.tree.variables[v].defs.len != 1 {
		return none
	}
	definition := x.tree.variables[v].defs[0]
	if definition.kind != .parameter || c.es_index_of(t, definition.node) or { -1 } != function
		|| x.tree.find_variable(c.unb_scope_of(x.root, t, body), x.tree.variables[v].name, -1) != v {
		return none
	}
	kind := if unb_has_write_after_initialization(x.tree, parameter.variable) {
		'let'
	} else {
		'const'
	}
	return '${kind} ${name} = ${c.un_text(t, parameter.default_node)};'
}

// unparams_replacement_text ports getReplacementText.
fn (mut c Checker) unparams_replacement_text(x &UnparamsCtx, identifier int, value UnparamsValue) string {
	t := x.t
	expression := un_outermost_ts_expression(t, identifier)
	parent := t.nodes[expression].parent
	mut text := if value.is_undefined() {
		'(void 0)'
	} else if value.variable >= 0 {
		x.tree.variables[value.variable].name
	} else {
		c.un_text(t, value.node)
	}
	if value.variable < 0 && value.node >= 0
		&& ((t.typ(value.node) == .unary_expression && !value.is_undefined())
			|| (un_is_type(t, parent, .member_expression)
				&& t.node(parent, .object) or { -1 } == expression
				&& c.un_member_object_needs_parens(t, x.tokens, value.node))
			|| (un_is_type(t, parent, .new_expression)
				&& t.node(parent, .callee) or { -1 } == expression)
			|| (un_is_type(t, parent, .expression_statement) && value.value.kind == .string_)) {
		text = '(${text})'
	}
	mut statement := t.nodes[identifier].parent
	for statement >= 0 && t.typ(statement) != .expression_statement {
		statement = t.nodes[statement].parent
	}
	start := t.nodes[identifier].start
	if statement >= 0 && t.nodes[statement].start == start
		&& c.unb_needs_semicolon(t, x.tokens, x.tokens.before(start, false), text) {
		text = ';${text}'
	}
	return text
}

// unparams_can_inline ports canInlineValue: the value of the parameter can be written where it is used.
fn (mut c Checker) unparams_can_inline(x &UnparamsCtx, parameter UnparamsParameter, result UnparamsResult) bool {
	t := x.t
	tree := x.tree
	value := result.value or { return false }
	if unb_has_write_after_initialization(tree, parameter.variable) {
		return false
	}
	references := tree.variables[parameter.variable].references
	mut identifiers := []int{cap: references.len}
	for r in references {
		identifiers << c.un_reference_node(t, tree.references[r].identifier) or { return false }
	}
	if identifiers.any(t.typ(it) == .jsx_identifier
		|| ((t.string_of(it, .name) or { '' }) == '__proto__'
			&& un_is_shorthand_property_value(t, it)))
	{
		return false
	}
	if value.variable < 0 {
		// A legacy literal of sloppy code can be invalid in strict code.
		if value.node < 0 || tree.is_strict(c.unb_scope_of(x.root, t, value.node)) {
			return true
		}
		for identifier in identifiers {
			if tree.is_strict(c.unb_scope_of(x.root, t, identifier)) {
				return false
			}
		}
		return true
	}
	variable := tree.variables[value.variable]
	scope := tree.scopes[variable.scope]
	// A default value that is a binding stays in the scope of the parameters.
	if scope.kind == .global || variable.name in ix_reserved_words
		|| result.message_id == 'always-default' || variable.defs.len == 0 {
		return false
	}
	definition := variable.defs[0]
	if definition.kind in [.parameter, .catch_clause] {
		return false
	}
	owner := c.es_index_of(t, definition.node) or { return false }
	if definition.kind == .variable && t.node(owner, .init) == none {
		return false
	}
	if definition.kind in [.variable, .class_name] {
		if scope.kind == .switch_statement {
			return false
		}
		for argument in result.arguments {
			if argument.node < 0 {
				continue
			}
			from := tree.scopes[c.unb_scope_of(x.root, t, argument.node)].variable_scope
			if from != scope.variable_scope || t.nodes[owner].end > t.nodes[argument.node].start {
				return false
			}
		}
	}
	for identifier in identifiers {
		resolved := tree.find_variable(c.unb_scope_of(x.root, t, identifier), variable.name, -1)
		if resolved != value.variable && resolved != parameter.variable {
			return false
		}
	}
	return true
}

// unparams_fixes ports getFix: the fixes that remove the parameter and its arguments, empty without one.
fn (mut c Checker) unparams_fixes(x &UnparamsCtx, parameter UnparamsParameter, result UnparamsResult, target UnfunctionsTarget) []Fix {
	t := x.t
	tree := x.tree
	node := target.node
	body := t.node(node, .body) or { return [] }
	variable := tree.variables[parameter.variable]
	if variable.defs.len != 1 {
		return []
	}
	mut identifiers := []int{cap: variable.references.len}
	for r in variable.references {
		reference := tree.references[r]
		identifier := c.un_reference_node(t, reference.identifier) or { return [] }
		if !reference.value_ref || unc_is_in_type_query(t, identifier) {
			return []
		}
		// The initializers of other parameters keep what they depend on.
		if !reference.init && !unfunctions_is_inside(t, identifier, body)
			&& !unfunctions_is_inside(t, identifier, parameter.node) {
			return []
		}
		identifiers << identifier
	}
	local_default := if result.message_id == 'always-default' {
		c.unparams_local_default(x, parameter, node, result.arguments) or { '' }
	} else {
		''
	}
	if local_default == '' && !c.unparams_can_inline(x, parameter, result) {
		return []
	}
	removals := result.arguments.filter(it.node >= 0
		&& !unfunctions_is_inside(t, it.node, parameter.node)).map(it.node)
	mut ranges := []UnparamsRemoval{}
	if parameter.parameter < 0 {
		ranges << c.unparams_parameter_removal(x, node, parameter.node) or { return [] }
		for removed in removals {
			range := c.un_argument_removal_range(t, x.tokens, removed) or { return [] }
			ranges << UnparamsRemoval{range.start, range.end, ''}
		}
	}
	if un_has_comment_in_range(x.tokens, t.nodes[node].start, t.nodes[body].start)
		|| (local_default != ''
			&& x.tokens.comments_inside(t.nodes[body].start, t.nodes[body].end).len > 0)
		|| target.calls.any(x.tokens.comments_inside(t.nodes[it].start, t.nodes[it].end).len > 0)
		|| ranges.any(un_has_comment_in_range(x.tokens, it.start, it.end)) {
		return []
	}
	if local_default == '' {
		for identifier in identifiers {
			parent := t.nodes[un_outermost_ts_expression(t, identifier)].parent
			if un_is_type(t, parent, .unary_expression)
				&& (t.string_of(parent, .operator) or { '' }) == 'delete' {
				return []
			}
		}
	}
	mut fixes := []Fix{}
	if parameter.parameter < 0 {
		for range in ranges {
			fixes << fix_replace_range(range.start, range.end, range.replacement)
		}
	} else {
		fixes << c.unc_remove_object_property(t, x.tokens, parameter.node)
		for removed in removals {
			fixes << c.unc_remove_object_property(t, x.tokens, removed)
		}
	}
	if local_default != '' {
		fixes << c.unparams_local_default_fix(x, node, body, local_default) or { return [] }
		return fixes
	}
	value := result.value or { return [] }
	for i, identifier in identifiers {
		if tree.references[variable.references[i]].init
			|| unfunctions_is_inside(t, identifier, parameter.node)
			|| removals.any(unfunctions_is_inside(t, identifier, it)) {
			continue
		}
		fixes << c.un_replace_reference_identifier(t, identifier, c.unparams_replacement_text(x,
			identifier, value))
	}
	return fixes
}

// unparams_local_default_fix writes the declaration of a local default at the start of the body.
fn (c &Checker) unparams_local_default_fix(x &UnparamsCtx, function int, body int, declaration string) ?Fix {
	t := x.t
	linebreak := c.unb_linebreak()
	indent := c.un_line_indent(t.nodes[function].start)
	body_indent := indent + c.un_indent_unit(t, x.tokens)
	if t.typ(body) != .block_statement {
		start, end := c.un_parenthesized_range(t, x.tokens, body)
		return fix_replace_range(start, end,
			'{${linebreak}${body_indent}${declaration}${linebreak}${body_indent}return ${c.src[start..end]};${linebreak}${indent}}')
	}
	directives := (t.list(body, .body) or { []int{} }).filter((t.string_of(it, .directive) or { '' }) != '')
	anchor := if directives.len > 0 {
		t.nodes[directives.last()].end
	} else {
		t.nodes[body].start + 1
	}
	next := x.tokens.after(anchor, false)?
	gap := c.src[anchor..next.start]
	mut suffix := ''
	if !gap.contains('\n') && !gap.contains('\r') {
		suffix = linebreak + if c.token_is(next, '}') { indent } else { body_indent }
	}
	return fix_replace_range(anchor, anchor, '${linebreak}${body_indent}${declaration}${suffix}')
}
