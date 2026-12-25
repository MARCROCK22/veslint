module rules

import estree
import json2
import time

// Port of the `unicorn/custom-error-definition` rule of eslint-plugin-unicorn 81.0.2 (option
// `checkNamePlacement`), with its fixes and suggestions. Some of its reports have a message of
// their own and no messageId.

const ucedf_messages = {
	'invalidExport':                   'Exported error name should match error class'
	'doNotPassMessageToSuper':         'Do not pass the error message to `super()` when the class defines a `message` accessor.'
	'doNotAssignMessageWithoutSetter': 'Do not assign to `this.message` when the class defines a `message` getter without a setter.'
	'missingOptionsParameter':         'Error constructors should accept an `options` parameter.'
	'invalidOptionsParameter':         'Error constructors should use a non-rest parameter named `options`.'
	'passMessageToSuper':              'Pass the error message to `super()` as the first argument.'
	'passOptionsToSuper':              'Pass `options` to `super()` as the second argument.'
	'preferPrototypeName':             'Prefer a non-enumerable `name` property on the error prototype.'
	'moveNameToPrototype':             'Move `name` to the error prototype.'
}

// UcedfClass is the class being checked: `check_placement` is the option `checkNamePlacement`.
struct UcedfClass {
	root            C.vt_node
	t               &estree.EsTree
	tokens          &SourceTokens
	node            int
	check_placement bool
}

fn ucedf_options(options []json2.Any) !bool {
	o := option_object(unicorn_custom_error_definition, options, ['checkNamePlacement'])!
	return o.bool_value('checkNamePlacement')!
}

// ucedf_class_name ports getClassName: the name in upper first, ending in `Error`.
fn ucedf_class_name(name string) string {
	if name == '' {
		return 'Error'
	}
	upper := name[..1].to_upper() + name[1..]
	if upper.to_lower().ends_with('error') {
		return upper[..upper.len - 5] + 'Error'
	}
	return upper + 'Error'
}

// ucedf_super_class_name ports getSuperClassName: `Foo` or the property of `a.Foo`.
fn ucedf_super_class_name(t &estree.EsTree, super_class int) ?string {
	if super_class < 0 {
		return none
	}
	if t.typ(super_class) == .identifier {
		return t.string_of(super_class, .name)
	}
	if t.typ(super_class) == .member_expression && !(t.flag(super_class, .computed) or { false }) {
		property := t.node(super_class, .property)?
		if t.typ(property) == .identifier {
			return t.string_of(property, .name)
		}
	}
	return none
}

// ucedf_valid_super_class ports hasValidSuperClass.
fn ucedf_valid_super_class(t &estree.EsTree, node int) bool {
	super_class := un_unwrap_ts_expression(t, t.node(node, .super_class) or { return false })
	name := ucedf_super_class_name(t, super_class) or { return false }
	return name != '' && utne_is_error_name(name)
}

// ucedf_native_base_name ports getNativeErrorBaseName: the built-in error the class extends,
// directly or through `globalThis`.
fn ucedf_native_base_name(t &estree.EsTree, node int) ?string {
	super_class := un_unwrap_ts_expression(t, t.node(node, .super_class)?)
	name := ucedf_super_class_name(t, super_class)?
	if name in un_builtin_errors && (t.typ(super_class) == .identifier
		|| un_node_matches_name_or_path(t, super_class, 'globalThis.${name}')) {
		return name
	}
	return none
}

// ucedf_has_standard_options ports hasStandardErrorOptions: a built-in error that takes
// `ErrorOptions` as its second argument (not AggregateError or SuppressedError).
fn ucedf_has_standard_options(t &estree.EsTree, node int) bool {
	name := ucedf_native_base_name(t, node) or { return false }
	return name !in ['AggregateError', 'SuppressedError']
}

// ucedf_can_use_prototype_name ports canUsePrototypeName.
fn (mut c Checker) ucedf_can_use_prototype_name(k UcedfClass) bool {
	if !k.check_placement || c.ecma_version < 2022 || ucedf_native_base_name(k.t, k.node) == none {
		return false
	}
	super_class := un_unwrap_ts_expression(k.t, k.t.node(k.node, .super_class) or { return false })
	object := if k.t.typ(super_class) == .member_expression {
		k.t.node(super_class, .object) or { return false }
	} else {
		super_class
	}
	return c.unb_is_global_identifier(k.root, k.t, object)
		&& c.unc_is_global_name_available(k.root, k.t, 'Object', k.node)
}

// ucedf_is_super ports isSuperExpression.
fn ucedf_is_super(t &estree.EsTree, node int) bool {
	if t.typ(node) != .expression_statement {
		return false
	}
	expression := t.node(node, .expression) or { return false }
	return t.typ(expression) == .call_expression
		&& un_node_matches_name_or_path(t, t.node(expression, .callee) or { return false }, 'super')
}

// ucedf_is_assignment ports isAssignmentStatement: `… = …;`.
fn ucedf_is_assignment(t &estree.EsTree, node int) bool {
	if t.typ(node) != .expression_statement {
		return false
	}
	expression := t.node(node, .expression) or { return false }
	return t.typ(expression) == .assignment_expression
		&& (t.string_of(expression, .operator) or { '' }) == '='
}

// ucedf_side is a side of the assignment of a statement.
fn ucedf_side(t &estree.EsTree, statement int, key estree.Key) int {
	return t.node(t.node(statement, .expression) or { return -1 }, key) or { -1 }
}

// ucedf_is_name_key ports isNameKey: `name`, `'name'`, `['name']`.
fn ucedf_is_name_key(t &estree.EsTree, key int, computed bool) bool {
	return (!computed && t.typ(key) == .identifier && ucedf_name(t, key) == 'name')
		|| (un_static_string_value(t, un_unwrap_ts_expression(t, key)) or { '' }) == 'name'
}

// ucedf_is_name_member ports isNameMember: `<object>.name`.
fn ucedf_is_name_member(t &estree.EsTree, node int, object_path string) bool {
	return node >= 0 && t.typ(node) == .member_expression
		&& un_node_matches_name_or_path(t, t.node(node, .object) or { return false }, object_path)
		&& ucedf_is_name_key(t, t.node(node, .property) or { return false }, t.flag(node, .computed) or {
			false
		})
}

// ucedf_is_name_assignment ports isNameAssignment: `<object>.name = …;`.
fn ucedf_is_name_assignment(t &estree.EsTree, node int, object_path string) bool {
	return ucedf_is_assignment(t, node)
		&& ucedf_is_name_member(t, ucedf_side(t, node, .left), object_path)
}

// ucedf_has_name_key: the key of the class member is `name`.
fn ucedf_has_name_key(t &estree.EsTree, member int) bool {
	return ucedf_is_name_key(t, t.node(member, .key) or { return false }, t.flag(member, .computed) or {
		false
	})
}

// ucedf_name_descriptor ports getPrototypeNameDescriptor: the descriptor of `name` in
// `Object.defineProperty(this.prototype, 'name', …)` or `Object.defineProperties(this.prototype,
// {name: …})`; -1 for anything else.
fn (mut c Checker) ucedf_name_descriptor(t &estree.EsTree, node int) int {
	if !un_is_method_call(t, node,
		objects:           ['Object']
		methods:           ['defineProperty', 'defineProperties']
		minimum_arguments: 2
		maximum_arguments: 3
		optional_call:     false
		optional_member:   false
		computed:          false
	) {
		return -1
	}
	args := t.list(node, .arguments) or { return -1 }
	if !un_node_matches_name_or_path(t, un_unwrap_ts_expression(t, args[0]), 'this.prototype') {
		return -1
	}
	key_or_descriptors := un_unwrap_ts_expression(t, args[1])
	callee := t.node(node, .callee) or { return -1 }
	if ucedf_name(t, t.node(callee, .property) or { -1 }) == 'defineProperty' {
		if args.len < 3 || (un_static_string_value(t, key_or_descriptors) or { '' }) != 'name' {
			return -1
		}
		return un_unwrap_ts_expression(t, args[2])
	}
	if args.len != 2 || t.typ(key_or_descriptors) != .object_expression {
		return -1
	}
	properties := t.list(key_or_descriptors, .properties) or { return -1 }
	if properties.any(t.typ(it) == .spread_element) {
		return -1
	}
	for i := properties.len - 1; i >= 0; i-- {
		if (c.un_property_name(t, properties[i]) or { '' }) != 'name' {
			continue
		}
		if (t.string_of(properties[i], .kind) or { '' }) == 'init'
			&& !(t.flag(properties[i], .method) or { false }) {
			return un_unwrap_ts_expression(t, t.node(properties[i], .value) or { return -1 })
		}
		return -1
	}
	return -1
}

// UcedfDefinition is what the static blocks give the name of the prototype: a value or a getter, or
// nothing the rule knows.
struct UcedfDefinition {
	value  int = -1
	getter int = -1
}

// ucedf_defined_prototype_name ports getDefinedPrototypeName.
fn (mut c Checker) ucedf_defined_prototype_name(t &estree.EsTree, node int, previous UcedfDefinition) UcedfDefinition {
	descriptor := c.ucedf_name_descriptor(t, node)
	if descriptor < 0 {
		return previous
	}
	// An unrecognized descriptor can replace the existing name or its getter.
	if t.typ(descriptor) != .object_expression {
		return UcedfDefinition{}
	}
	mut fields := map[string]int{}
	for property in t.list(descriptor, .properties) or { []int{} } {
		if t.typ(property) != .property || (t.string_of(property, .kind) or { '' }) != 'init' {
			return UcedfDefinition{}
		}
		key := c.un_property_name(t, property) or { return UcedfDefinition{} }
		if key !in ['value', 'writable', 'enumerable', 'configurable', 'get', 'set'] {
			return UcedfDefinition{}
		}
		fields[key] = t.node(property, .value) or { -1 }
	}
	has_setter := 'set' in fields
	if 'value' in fields || 'writable' in fields {
		if 'get' in fields || has_setter {
			return UcedfDefinition{}
		}
		if 'value' in fields {
			return UcedfDefinition{
				value: fields['value']
			}
		}
		// Converting an accessor to a data property drops the getter even without a new value.
		return if previous.value >= 0 { previous } else { UcedfDefinition{} }
	}
	// Updating only the setter preserves an existing getter, but drops a data value.
	if 'get' in fields {
		return UcedfDefinition{
			getter: fields['get']
		}
	}
	return if !has_setter || previous.getter >= 0 { previous } else { UcedfDefinition{} }
}

// ucedf_prototype_name_value ports getPrototypeNameValue: the value the static blocks and the getter
// give the name of the prototype, -1 when it is not known.
fn (mut c Checker) ucedf_prototype_name_value(t &estree.EsTree, static_blocks []int, getter int) int {
	mut definition := UcedfDefinition{
		getter: getter
	}
	for block in static_blocks {
		for statement in t.list(block, .body) or { []int{} } {
			if ucedf_is_name_assignment(t, statement, 'this.prototype') {
				definition = UcedfDefinition{
					value: ucedf_side(t, statement, .right)
				}
			} else if t.typ(statement) == .expression_statement {
				expression := t.node(statement, .expression) or { continue }
				if t.typ(expression) == .unary_expression
					&& (t.string_of(expression, .operator) or { '' }) == 'delete'
					&& ucedf_is_name_member(t, t.node(expression, .argument) or { -1 }, 'this.prototype') {
					definition = UcedfDefinition{}
				} else {
					definition = c.ucedf_defined_prototype_name(t, expression, definition)
				}
			}
		}
	}
	if definition.getter >= 0 {
		function := un_unwrap_ts_expression(t, definition.getter)
		if unb_is_function(t, function) && t.node(function, .body) != none
			&& !(t.flag(function, .async) or { false })
			&& !(t.flag(function, .generator) or { false }) {
			return un_function_return_expression(t, function)
		}
	}
	return definition.value
}

// ucedf_is_message_accessor ports isMessageAccessor: an instance `get message()` or
// `set message()`.
fn ucedf_is_message_accessor(t &estree.EsTree, node int, kind string) bool {
	if t.typ(node) != .method_definition || (t.string_of(node, .kind) or { '' }) != kind
		|| (t.flag(node, .static_) or { false }) || (t.flag(node, .computed) or { false }) {
		return false
	}
	key := t.node(node, .key) or { return false }
	return t.typ(key) == .identifier && (t.string_of(key, .name) or { '' }) == 'message'
}

// ucedf_is_missing_or_undefined ports isMissingOrUndefined.
fn ucedf_is_missing_or_undefined(t &estree.EsTree, node int) bool {
	return node < 0 || un_is_undefined(t, un_unwrap_ts_expression(t, node))
}

// ucedf_parameter_identifier ports getParameterIdentifier: the identifier of `a`, `a = …` or a
// parameter property; -1 for anything else.
fn ucedf_parameter_identifier(t &estree.EsTree, parameter int) int {
	if parameter < 0 {
		return -1
	}
	match t.typ(parameter) {
		.ts_parameter_property {
			return ucedf_parameter_identifier(t, t.node(parameter, .parameter) or { -1 })
		}
		.identifier {
			return parameter
		}
		.assignment_pattern {
			left := t.node(parameter, .left) or { return -1 }
			return if t.typ(left) == .identifier { left } else { -1 }
		}
		else {
			return -1
		}
	}
}

fn ucedf_name(t &estree.EsTree, node int) string {
	return if node < 0 { '' } else { t.string_of(node, .name) or { '' } }
}

// ucedf_is_options ports isOptionsIdentifier.
fn ucedf_is_options(t &estree.EsTree, node int) bool {
	if node < 0 {
		return false
	}
	return ucedf_name(t, ucedf_parameter_identifier(t, un_unwrap_ts_expression(t, node))) == 'options'
}

// ucedf_comment_right_after ports hasCommentImmediatelyAfter.
fn ucedf_comment_right_after(t &estree.EsTree, tokens &SourceTokens, node int) bool {
	after := tokens.after(t.nodes[node].end, true) or { return false }
	return after.is_comment()
}

// ucedf_has_this_or_super ports hasThisOrSuper.
fn ucedf_has_this_or_super(t &estree.EsTree, node int) bool {
	if t.typ(node) in [.this_expression, .super] {
		return true
	}
	return t.children(node).any(ucedf_has_this_or_super(t, it))
}

// ucedf_options_parameter ports getOptionsParameterText: the text of the parameter a fix adds.
fn (c &Checker) ucedf_options_parameter(t &estree.EsTree, first int) string {
	if c.is_typescript_file()
		|| t.node(ucedf_parameter_identifier(t, first), .type_annotation) != none {
		return 'options?: ErrorOptions'
	}
	return 'options'
}

// ucedf_can_add_options ports canAddOptionsParameter: neither the constructor nor what is outside it
// has another `options` its code uses.
fn (mut c Checker) ucedf_can_add_options(root C.vt_node, t &estree.EsTree, tokens &SourceTokens, function int) bool {
	params := t.list(function, .params) or { return false }
	if params.len == 0 || ucedf_comment_right_after(t, tokens, params[0]) {
		return false
	}
	tree := c.scope_tree(root)
	scope := tree.function_scope_of(t.ts_node(function) or { return false })
	return scope >= 0 && tree.set_get(scope, 'options') == none
		&& tree.scopes[scope].through.all(tree.references[it].name != 'options')
}

// ucedf_is_name_parameter_property ports isNameParameterProperty: `constructor(public name)`.
fn ucedf_is_name_parameter_property(t &estree.EsTree, parameter int) bool {
	return t.typ(parameter) == .ts_parameter_property
		&& ucedf_name(t, ucedf_parameter_identifier(t, parameter)) == 'name'
}

// ucedf_is_same_identifier ports isSameIdentifier.
fn ucedf_is_same_identifier(t &estree.EsTree, from int, identifier int) bool {
	if from < 0 || identifier < 0 {
		return false
	}
	node := un_unwrap_ts_expression(t, from)
	return node >= 0 && t.typ(node) == .identifier && ucedf_name(t, node) == ucedf_name(t, identifier)
}

// ucedf_super_argument is an argument of the call of a `super()` statement, -1 if it has none.
fn ucedf_super_argument(t &estree.EsTree, statement int, i int) int {
	call := t.node(statement, .expression) or { return -1 }
	return ucedf_argument(t.list(call, .arguments) or { []int{} }, i)
}

fn ucedf_argument(args []int, i int) int {
	return if i < args.len { args[i] } else { -1 }
}

// ucedf_opening_paren is the `(` of the arguments of the `super()` call.
fn (c &Checker) ucedf_opening_paren(t &estree.EsTree, tokens &SourceTokens, call int) ?SourceToken {
	callee := t.node(call, .callee)?
	return c.un_token_after_punctuator(tokens, t.nodes[callee].end, '(')
}

// ucedf_super_options_fix ports fixSuperOptionsArgument; none when it does not fix.
fn (c &Checker) ucedf_super_options_fix(t &estree.EsTree, tokens &SourceTokens, call int, message_text string) ?Fix {
	if tokens.comments_inside(t.nodes[call].start, t.nodes[call].end).len > 0 {
		return none
	}
	args := t.list(call, .arguments) or { []int{} }
	if args.len == 0 {
		opening := c.ucedf_opening_paren(t, tokens, call)?
		return fix_insert_at(opening.end, '${message_text}, options')
	}
	if args.len != 1 || t.typ(args[0]) == .spread_element || c.un_is_parenthesized(t, tokens, args[0]) {
		return none
	}
	if message_text != 'undefined' && ucedf_is_missing_or_undefined(t, args[0]) {
		return fix_replace_range(t.nodes[args[0]].start, t.nodes[args[0]].end, '${message_text}, options')
	}
	return fix_insert_at(t.nodes[args[0]].end, ', options')
}

// ucedf_super_message_fix ports fixSuperMessageArgument; none when it does not fix.
fn (c &Checker) ucedf_super_message_fix(t &estree.EsTree, tokens &SourceTokens, call int, message_text string) ?Fix {
	if tokens.comments_inside(t.nodes[call].start, t.nodes[call].end).len > 0 {
		return none
	}
	args := t.list(call, .arguments) or { []int{} }
	if args.len == 0 {
		opening := c.ucedf_opening_paren(t, tokens, call)?
		return fix_insert_at(opening.end, '${message_text}, options')
	}
	if !ucedf_is_missing_or_undefined(t, args[0]) || c.un_is_parenthesized(t, tokens, args[0]) {
		return none
	}
	return fix_replace_range(t.nodes[args[0]].start, t.nodes[args[0]].end, if args.len == 1 {
		'${message_text}, options'
	} else {
		message_text
	})
}

// ucedf_has_inline_options ports hasInlineErrorOptions: `super()` already forwards the error
// options inline, as `super('Fixed message', {cause})`.
fn (mut c Checker) ucedf_has_inline_options(t &estree.EsTree, call int, options_parameter int) bool {
	args := t.list(call, .arguments) or { []int{} }
	if args.len != 2 {
		return false
	}
	options_argument := un_unwrap_ts_expression(t, args[1])
	if t.typ(options_argument) != .object_expression {
		return false
	}
	properties := t.list(options_argument, .properties) or { []int{} }
	if properties.len != 1 || (c.un_property_name(t, properties[0]) or { return false }) != 'cause' {
		return false
	}
	// A dedicated `options` parameter is only unneeded when `super()` already forwards its
	// `cause`.
	if options_parameter >= 0 {
		mut cause := un_unwrap_ts_expression(t, t.node(properties[0], .value) or { return false })
		if t.typ(cause) == .chain_expression {
			cause = t.node(cause, .expression) or { return false }
		}
		return un_is_member(t, cause,
			properties: ['cause']
			objects:    [ucedf_name(t, ucedf_parameter_identifier(t, options_parameter))]
		)
	}
	// Without one, a fixed message plus an inline cause needs no parameter either.
	return un_static_string_value(t, un_unwrap_ts_expression(t, args[0])) != none
}

// ucedf_options_problem ports getErrorOptionsProblem.
fn (mut c Checker) ucedf_options_problem(root C.vt_node, t &estree.EsTree, tokens &SourceTokens, constructor int, super_statement int, has_message_accessor bool) ?Finding {
	value := t.node(constructor, .value) or { return none }
	parameters := t.list(value, .params) or { []int{} }
	if parameters.len == 0 {
		return none
	}
	first := parameters[0]
	first_identifier := ucedf_parameter_identifier(t, first)
	if first_identifier < 0 {
		return none
	}
	call := t.node(super_statement, .expression) or { return none }
	args := t.list(call, .arguments) or { []int{} }
	mut options_parameter := -1
	for parameter in parameters {
		if ucedf_is_options(t, parameter) {
			options_parameter = parameter
			break
		}
	}
	if options_parameter == first {
		if !ucedf_is_options(t, ucedf_argument(args, 1)) {
			mut finding := Finding{
				stmt:       c.es_tree_position(t, call)
				message_id: 'passOptionsToSuper'
			}
			if !ucedf_is_same_identifier(t, ucedf_argument(args, 0), first_identifier) {
				if fix := c.ucedf_super_options_fix(t, tokens, call, 'undefined') {
					finding = Finding{
						...finding
						has_fix: true
						fix:     fix
					}
				}
			}
			return finding
		}
		return none
	}
	// When `super()` already forwards the options inline, a dedicated `options` parameter is not
	// needed; the message is still checked.
	has_inline_options := c.ucedf_has_inline_options(t, call, options_parameter)
	if has_inline_options && options_parameter < 0 {
		return none
	}
	pass_message := !has_message_accessor && ucedf_name(t, first_identifier) == 'message'
	message_text := if pass_message { ucedf_name(t, first_identifier) } else { 'undefined' }
	if parameters.len < 2 {
		mut finding := Finding{
			stmt:       c.es_tree_position(t, first)
			message_id: 'missingOptionsParameter'
		}
		// fixMissingOptionsParameter
		if c.ucedf_can_add_options(root, t, tokens, value) {
			if super_fix := c.ucedf_super_options_fix(t, tokens, call, message_text) {
				has_fix, fix := c.merge_fixes([
					fix_insert_at(t.nodes[first].end, ', ' + c.ucedf_options_parameter(t, first)),
					super_fix,
				]) or { return none }
				finding = Finding{
					...finding
					has_fix: has_fix
					fix:     fix
				}
			}
		}
		return finding
	}
	if options_parameter < 0 {
		key := t.node(constructor, .key) or { constructor }
		return Finding{
			stmt:       c.es_tree_position(t, key)
			message_id: 'invalidOptionsParameter'
		}
	}
	if pass_message && !ucedf_is_same_identifier(t, ucedf_argument(args, 0), first_identifier) {
		mut finding := Finding{
			stmt:       c.es_tree_position(t, call)
			message_id: 'passMessageToSuper'
		}
		if fix := c.ucedf_super_message_fix(t, tokens, call, message_text) {
			finding = Finding{
				...finding
				has_fix: true
				fix:     fix
			}
		}
		return finding
	}
	if has_inline_options || ucedf_is_options(t, ucedf_argument(args, 1)) {
		return none
	}
	mut finding := Finding{
		stmt:       c.es_tree_position(t, call)
		message_id: 'passOptionsToSuper'
	}
	if !ucedf_is_same_identifier(t, ucedf_argument(args, 0), ucedf_parameter_identifier(t,
		options_parameter))
	{
		if fix := c.ucedf_super_options_fix(t, tokens, call, message_text) {
			finding = Finding{
				...finding
				has_fix: true
				fix:     fix
			}
		}
	}
	return finding
}

// ucedf_has_body: the constructor has a body (an overload has none).
fn ucedf_has_body(t &estree.EsTree, constructor int) bool {
	value := t.node(constructor, .value) or { return false }
	return t.node(value, .body) != none
}

fn ucedf_name_error(c &Checker, t &estree.EsTree, node int, name string) Finding {
	return Finding{
		stmt: c.es_tree_position(t, node)
		text: 'The `name` property should be set to `${name}`.'
	}
}

// ucedf_invalid_name ports getInvalidNameProblem: the name is not the static text `name`.
fn ucedf_invalid_name(c &Checker, t &estree.EsTree, value int, fallback int, name string) ?Finding {
	if value >= 0 {
		if (un_static_string_value(t, un_unwrap_ts_expression(t, value)) or {
			return ucedf_name_error(c, t, value, name)
		}) == name {
			return none
		}
		return ucedf_name_error(c, t, value, name)
	}
	return ucedf_name_error(c, t, fallback, name)
}

// ucedf_prototype_block ports getPrototypeNameBlock.
fn (c &Checker) ucedf_prototype_block(k UcedfClass, name string, indent string) string {
	linebreak := un_linebreak(c.src)
	return 'static {' + linebreak + indent + c.un_indent_unit(k.t, k.tokens) +
		"Object.defineProperty(this.prototype, 'name', {value: '" + name +
		"', writable: true, configurable: true});" + linebreak + indent + '}'
}

// ucedf_name_property_text ports getNameProperty: what defines the name, inserted right after the
// `{` of the class body, with the line ending of the file and the indentation of the members.
fn (mut c Checker) ucedf_name_property_text(k UcedfClass, class_name string) string {
	t := k.t
	linebreak := un_linebreak(c.src)
	class_body := t.node(k.node, .body) or { return '' }
	members := t.list(class_body, .body) or { []int{} }
	indent := if members.len > 0 {
		c.un_line_indent(t.nodes[members[0]].start)
	} else {
		c.un_line_indent(t.nodes[k.node].start) + c.un_indent_unit(t, k.tokens)
	}
	text := if c.ucedf_can_use_prototype_name(k) && ucedf_decorators(t, k.node) == 0
		&& !c.ucedf_has_conflicting_name(t, k.node, -1) {
		c.ucedf_prototype_block(k, class_name, indent)
	} else {
		"name = '${class_name}';"
	}
	has_own_line_break := c.src[t.nodes[class_body].start + 1..].starts_with(linebreak)
	return linebreak + indent + text + if has_own_line_break {
		''
	} else {
		linebreak + c.un_line_indent(t.nodes[k.node].start)
	}
}

fn ucedf_decorators(t &estree.EsTree, node int) int {
	return (t.list(node, .decorators) or { []int{} }).len
}

// ucedf_is_other_assignment ports isOtherInstanceAssignment: `this.<other than name> = …;` without
// side effects.
fn (mut c Checker) ucedf_is_other_assignment(t &estree.EsTree, statement int) bool {
	if !ucedf_is_assignment(t, statement) {
		return false
	}
	left := ucedf_side(t, statement, .left)
	if t.typ(left) != .member_expression
		|| t.typ(t.node(left, .object) or { return false }) != .this_expression {
		return false
	}
	property := c.un_static_property_name(t, left) or { return false }
	return property !in ['name', '__proto__']
		&& !unb_has_possible_side_effect(t, ucedf_side(t, statement, .right))
}

// ucedf_has_conflicting_name ports hasConflictingNameMember: a member of the class can define the
// name too, or see it before it is defined.
fn (mut c Checker) ucedf_has_conflicting_name(t &estree.EsTree, class int, name_field_index int) bool {
	class_body := t.node(class, .body) or { return false }
	for index, member in t.list(class_body, .body) or { []int{} } {
		if index == name_field_index {
			continue
		}
		typ := t.typ(member)
		if typ == .static_block || ucedf_decorators(t, member) > 0 {
			return true
		}
		if typ in [.property_definition, .accessor_property] {
			if (t.flag(member, .static_) or { false }) || index < name_field_index {
				return true
			}
			if value := t.node(member, .value) {
				if unb_has_possible_side_effect(t, value) {
					return true
				}
			}
		}
		if t.flag(member, .computed) or { false } {
			// getPropertyName knows no auto-accessors.
			if typ !in [.method_definition, .property_definition] {
				return true
			}
			if (c.un_property_name(t, member) or { return true }) == 'name' {
				return true
			}
		}
		if ucedf_has_name_key(t, member) {
			return true
		}
	}
	return false
}

// ucedf_constructor_assignments ports getConstructorAssignments: the statements after the `super()`
// the constructor starts with; none when it has another shape.
fn ucedf_constructor_assignments(t &estree.EsTree, constructor int) ?[]int {
	if constructor < 0 {
		return []int{}
	}
	function := t.node(constructor, .value)?
	statements := t.list(t.node(function, .body)?, .body)?
	if statements.len == 0 || !ucedf_is_super(t, statements[0])
		|| (t.list(function, .params) or { []int{} }).any(ucedf_is_name_parameter_property(t, it)) {
		return none
	}
	return statements[1..].clone()
}

// ucedf_prototype_name_node ports getPrototypeNameNode: the field, or the assignment of the
// constructor, that can move to the prototype; -1 for none.
fn (mut c Checker) ucedf_prototype_name_node(k UcedfClass, name_field int, constructor int) int {
	t := k.t
	assignments := ucedf_constructor_assignments(t, constructor) or { return -1 }
	members := t.list(t.node(k.node, .body) or { return -1 }, .body) or { []int{} }
	name_field_index := if name_field >= 0 { members.index(name_field) } else { members.len }
	if ucedf_decorators(t, k.node) > 0 || c.ucedf_has_conflicting_name(t, k.node, name_field_index) {
		return -1
	}
	name_assignment := if name_field < 0 && assignments.len > 0
		&& ucedf_is_name_assignment(t, assignments[0], 'this') {
		assignments[0]
	} else {
		-1
	}
	if name_field < 0 && name_assignment < 0 {
		return -1
	}
	for statement in assignments {
		if statement != name_assignment && !c.ucedf_is_other_assignment(t, statement) {
			return -1
		}
	}
	mut value := -1
	if name_field >= 0 {
		// Explicit TypeScript field declarations and decorators stay in place.
		if t.node(name_field, .type_annotation) != none {
			return -1
		}
		first := un_first_token(t, k.tokens, name_field, 0) or { return -1 }
		key := t.node(name_field, .key) or { return -1 }
		key_token := un_first_token(t, k.tokens, key, 0) or { return -1 }
		expected := if t.flag(name_field, .computed) or { false } {
			'['
		} else {
			c.token_text(key_token)
		}
		if c.token_text(first) != expected {
			return -1
		}
		value = t.node(name_field, .value) or { -1 }
	} else {
		value = ucedf_side(t, name_assignment, .right)
	}
	name := un_static_string_value(t, value) or { return -1 }
	if name != ucedf_name(t, t.node(k.node, .id) or { -1 }) {
		return -1
	}
	return if name_field >= 0 { name_field } else { name_assignment }
}

// ucedf_prototype_name_problem ports getPrototypeNameProblem.
fn (mut c Checker) ucedf_prototype_name_problem(k UcedfClass, name_field int, constructor int) ?Finding {
	t := k.t
	name := ucedf_name(t, t.node(k.node, .id)?)
	if name != ucedf_class_name(name) || !c.ucedf_can_use_prototype_name(k) {
		return none
	}
	node := c.ucedf_prototype_name_node(k, name_field, constructor)
	if node < 0 {
		return none
	}
	member := if name_field >= 0 { name_field } else { constructor }
	finding := Finding{
		stmt:       c.es_tree_position(t, node)
		message_id: 'preferPrototypeName'
	}
	first_line, _ := t.line_column(t.nodes[member].start)
	last_line, _ := t.line_column(t.nodes[node].end)
	if k.tokens.comments_before(t.nodes[member].start).len > 0 {
		return finding
	}
	for token in k.tokens.all {
		if !token.is_comment() {
			continue
		}
		start_line, _ := t.line_column(token.start)
		end_line, _ := t.line_column(token.end)
		if start_line <= last_line && end_line >= first_line - 1 {
			return finding
		}
	}
	indent := c.un_line_indent(t.nodes[member].start)
	block := c.ucedf_prototype_block(k, name, indent)
	mut fixes := []Fix{}
	if name_field >= 0 {
		fixes << fix_replace_range(t.nodes[name_field].start, t.nodes[name_field].end, block)
	} else {
		fixes << fix_insert_at(t.nodes[constructor].start, block + un_linebreak(c.src) + indent)
		fixes << c.unc_remove_statement(t, k.tokens, node, node, false)
	}
	_, fix := c.merge_fixes(fixes) or { return finding }
	return Finding{
		...finding
		suggestions: [
			Suggestion{
				message_id: 'moveNameToPrototype'
				fix:        fix
			},
		]
	}
}

fn (mut c Checker) lint_unicorn_custom_error_definition(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	check_placement := ucedf_options(c.rule_options(unicorn_custom_error_definition))!
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for node in 0 .. t.nodes.len {
		match t.typ(node) {
			.class_declaration {
				stats.checked++
				findings << c.ucedf_definition(UcedfClass{root, t, tokens, node, check_placement})!
			}
			.assignment_expression {
				stats.checked++
				right := t.node(node, .right) or { continue }
				if t.typ(right) == .class_expression {
					findings << c.ucedf_definition(UcedfClass{root, t, tokens, right, check_placement})!
				}
				left := t.node(node, .left) or { continue }
				if t.typ(left) == .member_expression {
					object := t.node(left, .object) or { continue }
					if t.typ(object) == .identifier
						&& (t.string_of(object, .name) or { '' }) == 'exports' {
						if finding := c.ucedf_export(t, node) {
							findings << finding
						}
					}
				}
			}
			else {}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// ucedf_definition ports customErrorDefinition.
fn (mut c Checker) ucedf_definition(k UcedfClass) ![]Finding {
	t := k.t
	tokens := k.tokens
	node := k.node
	mut out := []Finding{}
	if (t.flag(node, .abstract_) or { false }) || !ucedf_valid_super_class(t, node) {
		return out
	}
	id := t.node(node, .id) or { return out }
	name := t.string_of(id, .name) or { return out }
	class_name := ucedf_class_name(name)
	if name != class_name {
		out << Finding{
			stmt: c.es_tree_position(t, id)
			text: 'Invalid class name, use `${class_name}`.'
		}
	}
	class_body := t.node(node, .body) or { return out }
	body := t.list(class_body, .body) or { []int{} }
	constructors := body.filter((t.string_of(it, .kind) or { '' }) == 'constructor')
	with_body := constructors.filter(ucedf_has_body(t, it))
	constructor := if with_body.len > 0 {
		with_body[0]
	} else if constructors.len > 0 {
		constructors[0]
	} else {
		-1
	}
	mut name_field := -1
	// Methods and auto-accessors replace earlier getters. A setter only adds the setter to the
	// accessor pair.
	mut name_member := -1
	for member in body {
		typ := t.typ(member)
		if typ !in [.property_definition, .accessor_property, .method_definition]
			|| (t.flag(member, .static_) or { false }) || !ucedf_has_name_key(t, member) {
			continue
		}
		if typ == .property_definition {
			name_field = member
		} else if typ == .accessor_property || (t.string_of(member, .kind) or { '' }) != 'set' {
			name_member = member
		}
	}
	if finding := c.ucedf_prototype_name_problem(k, name_field, constructor) {
		out << finding
	}
	static_blocks := body.filter(t.typ(it) == .static_block)
	name_value := if name_field >= 0 && !(t.flag(name_field, .declare_) or { false }) {
		t.node(name_field, .value) or { -1 }
	} else {
		name_getter := if name_member >= 0 && (t.string_of(name_member, .kind) or { '' }) == 'get' {
			t.node(name_member, .value) or { -1 }
		} else {
			-1
		}
		c.ucedf_prototype_name_value(t, static_blocks, name_getter)
	}
	if constructor < 0 {
		finding := ucedf_invalid_name(c, t, name_value, node, name) or { return out }
		field_value := if name_field >= 0 { t.node(name_field, .value) or { -1 } } else { -1 }
		mut fix := ?Fix(none)
		if field_value >= 0 {
			value := un_unwrap_ts_expression(t, field_value)
			if un_static_string_value(t, value) != none {
				fix = fix_replace_range(t.nodes[value].start, t.nodes[value].end, "'${name}'")
			} else if !unb_has_possible_side_effect(t, value)
				&& tokens.comments_inside(t.nodes[field_value].start, t.nodes[field_value].end).len == 0 {
				fix = fix_replace_range(t.nodes[field_value].start, t.nodes[field_value].end, "'${name}'")
			}
		} else if name_field < 0 && name_member < 0 && static_blocks.len == 0 {
			// A static block may define a name of the prototype the rule cannot infer, and an added
			// field would shadow an existing member with the name.
			fix = fix_insert_at(t.nodes[class_body].start + 1, c.ucedf_name_property_text(k, name))
		}
		if f := fix {
			out << Finding{
				...finding
				has_fix: true
				fix:     f
			}
		} else {
			out << finding
		}
		return out
	}
	has_getter := body.any(ucedf_is_message_accessor(t, it, 'get'))
	has_setter := body.any(ucedf_is_message_accessor(t, it, 'set'))
	check_options := name == class_name && ucedf_has_standard_options(t, node)
	out << c.ucedf_constructor_body(k.root, t, tokens, constructor, name, name_value, has_getter,
		has_setter, check_options)!
	return out
}

// ucedf_constructor_body ports getConstructorBodyProblems.
fn (mut c Checker) ucedf_constructor_body(root C.vt_node, t &estree.EsTree, tokens &SourceTokens, constructor int, name string, name_value int, has_getter bool, has_setter bool, check_options bool) ![]Finding {
	mut out := []Finding{}
	value := t.node(constructor, .value) or { return out }
	// A constructor without a body (TypeScript).
	block := t.node(value, .body) or { return out }
	statements := t.list(block, .body) or { []int{} }
	mut super_index := -1
	mut message_index := -1
	for i, statement in statements {
		if super_index < 0 && ucedf_is_super(t, statement) {
			super_index = i
		}
		if message_index < 0 && ucedf_is_assignment(t, statement)
			&& un_node_matches_name_or_path(t, ucedf_side(t, statement, .left), 'this.message') {
			message_index = i
		}
	}
	has_accessor := has_getter || has_setter
	mut has_body_problem := false
	if super_index < 0 {
		has_body_problem = true
		out << Finding{
			stmt: c.es_tree_position(t, block)
			text: 'Missing call to `super()` in constructor.'
		}
	} else if has_accessor && !ucedf_is_missing_or_undefined(t, ucedf_super_argument(t,
		statements[super_index], 0)) {
		has_body_problem = true
		out << Finding{
			stmt:       c.es_tree_position(t, statements[super_index])
			message_id: 'doNotPassMessageToSuper'
		}
	} else if has_getter && !has_setter && message_index >= 0 {
		has_body_problem = true
		out << Finding{
			stmt:       c.es_tree_position(t, statements[message_index])
			message_id: 'doNotAssignMessageWithoutSetter'
		}
	} else if !has_setter && message_index >= 0 {
		has_body_problem = true
		super_statement := statements[super_index]
		fixes := c.ucedf_message_fix(root, t, tokens, value, statements, super_index, message_index)
		has_fix, fix := c.merge_fixes(fixes)!
		out << Finding{
			stmt:    c.es_tree_position(t, super_statement)
			text:    'Pass the error message to `super()` instead of setting `this.message`.'
			has_fix: has_fix
			fix:     fix
		}
	}
	// The last assignment of the constructor, a parameter property, or what the class defines.
	mut effective_name := name_value
	for parameter in t.list(value, .params) or { []int{} } {
		if ucedf_is_name_parameter_property(t, parameter) {
			effective_name = parameter
			break
		}
	}
	for statement in statements {
		if ucedf_is_name_assignment(t, statement, 'this') {
			effective_name = ucedf_side(t, statement, .right)
		}
	}
	mut has_valid_name := true
	if finding := ucedf_invalid_name(c, t, effective_name, block, name) {
		has_valid_name = false
		out << finding
	}
	if !has_valid_name || !check_options || has_body_problem {
		return out
	}
	if problem := c.ucedf_options_problem(root, t, tokens, constructor, statements[super_index],
		has_accessor)
	{
		out << problem
	}
	return out
}

// ucedf_message_fix is the fix of the `this.message = …` problem: the message goes to `super()`
// (with `options` when the constructor gets that parameter) and the assignment goes away; [] when
// it does not fix.
fn (mut c Checker) ucedf_message_fix(root C.vt_node, t &estree.EsTree, tokens &SourceTokens, function int, statements []int, super_index int, message_index int) []Fix {
	if message_index < super_index {
		return []
	}
	expression := statements[message_index]
	rhs := t.node(t.node(expression, .expression) or { return [] }, .right) or { return [] }
	params := t.list(function, .params) or { []int{} }
	first := ucedf_argument(params, 0)
	second := ucedf_argument(params, 1)
	first_identifier := ucedf_parameter_identifier(t, first)
	add_options_parameter := params.len == 1 && first_identifier >= 0
		&& !ucedf_is_options(t, first)
	// The `super()` call is before the message assignment, so there is always a previous
	// statement.
	start := t.nodes[statements[message_index - 1]].end
	end := t.nodes[expression].end
	if add_options_parameter && !c.ucedf_can_add_options(root, t, tokens, function) {
		return []
	}
	if un_has_comment_in_range(tokens, start, end) || ucedf_comment_right_after(t, tokens, expression) {
		return []
	}
	call := t.node(statements[super_index], .expression) or { return [] }
	if tokens.comments_inside(t.nodes[call].start, t.nodes[call].end).len > 0 {
		return []
	}
	add_options_argument := add_options_parameter || ucedf_is_options(t, second)
	args := t.list(call, .arguments) or { []int{} }
	mut fixes := []Fix{}
	if args.len == 0 {
		if message_index != super_index + 1 || ucedf_has_this_or_super(t, rhs) {
			return []
		}
		opening := c.ucedf_opening_paren(t, tokens, call) or { return [] }
		text := c.un_parenthesized_text(t, tokens, rhs)
		fixes << fix_insert_at(opening.end, if add_options_argument {
			'${text}, options'
		} else {
			text
		})
	} else if c.un_text(t, un_unwrap_ts_expression(t, args[0])) != c.un_text(t,
		un_unwrap_ts_expression(t, rhs)) {
		return []
	} else if add_options_argument && args.len == 1 {
		if c.un_is_parenthesized(t, tokens, args[0]) {
			return []
		}
		fixes << fix_insert_at(t.nodes[args[0]].end, ', options')
	}
	if add_options_parameter {
		fixes << fix_insert_at(t.nodes[first].end, ', ' + c.ucedf_options_parameter(t, first))
	}
	replacement := if c.un_needs_semicolon(t, tokens, tokens.before(t.nodes[expression].start,
		false), none)
	{
		';'
	} else {
		''
	}
	fixes << fix_replace_range(start, end, replacement)
	return fixes
}

// ucedf_export ports customErrorExport: `exports.Name = class Name extends Error {}`.
fn (c &Checker) ucedf_export(t &estree.EsTree, node int) ?Finding {
	left := t.node(node, .left)?
	property := t.node(left, .property)?
	right := t.node(node, .right)?
	if t.typ(right) != .class_expression || !ucedf_valid_super_class(t, right) {
		return none
	}
	id := t.node(right, .id)?
	error_name := t.string_of(id, .name)?
	computed := t.flag(left, .computed) or { false }
	property_value := un_unwrap_ts_expression(t, property)
	exports_name := if computed {
		un_static_string_value(t, property_value)?
	} else {
		t.string_of(property, .name)?
	}
	if exports_name == error_name {
		return none
	}
	replaced := if computed { property_value } else { property }
	return Finding{
		stmt:       c.es_tree_position(t, property)
		message_id: 'invalidExport'
		has_fix:    true
		fix:        fix_replace_range(t.nodes[replaced].start, t.nodes[replaced].end, if computed {
			"'${error_name}'"
		} else {
			error_name
		})
	}
}
