module rules

import jsregexp
import math
import treesitter { children, named_children, node_end, node_field, node_kind, node_parent, node_start }

// Port of getStaticValue from @eslint-community/eslint-utils 4.10.1 (what typescript-eslint's
// util.getStaticValue is), with getStaticPropertyNameValue, getStringIfConstant and
// getPropertyName, and the typescript-eslint entry points getStaticMemberAccessValue and
// isStaticMemberAccessOfValue (util/misc.js). It evaluates an ESTree expression on the
// tree-sitter tree with JavaScript semantics; identifiers are resolved with the scope analysis of
// scope.v (findVariable from the global scope, like the typescript-eslint rules). Where JavaScript
// would throw (a TypeError, a SyntaxError of RegExp, a stack overflow), the value is not static,
// like eslint-utils' try/catch: the exception ends the whole evaluation there, whatever was
// already evaluated, and so does veslint (StvContext.aborted).
//
// The values and the objects of JavaScript are in static_objects.v, its operators in
// static_operators.v, and the builtin functions of Node 26 in static_functions.v and the files it
// names: here, only the nodes that eslint-utils evaluates.
// What is not as in eslint-utils (tests/static_value_cases.json has statements of each):
// - the builtin objects and the RegExp of a literal are as new for each evaluation, where in ESLint
//   what one does to them (only a builtin function that another one calls can:
//   `[/a/g].some(RegExp.prototype.test, …)`) stays for the next ones, of any rule and any file;
// - the source of a function (`Function('return 1')`) is not compiled, and the text of a number or a
//   date for the locale of the machine (`[1].join()` never asks for it, `({ toString:
//   (1).toLocaleString }) + ''` does) is not written: not static;
// - the name of the time zone in the text of a date (`String(new Date(0))`) is the English one, where
//   Node writes it in the language of the machine;
// - the depth where the stack overflows: stv_max_depth;
// - an evaluation of more than js_max_work steps, an array of more than js_max_elements elements or
//   a search of a regular expression that never ends (jsregexp) is not static, where ESLint takes
//   minutes or runs out of memory.

// StaticValue is the result of getStaticValue: `found` is false where eslint-utils returns null.
// `optional` is set when an optional chain short-circuited (ESLint's `{optional: true}`).
struct StaticValue {
	found    bool
	value    JsAny
	optional bool
}

// StvContext is the state of one evaluation: the objects of JavaScript and the recursion depth.
// `aborted` is set where eslint-utils' evaluation throws: its try/catch is around the whole
// getStaticValue, so the answer is null wherever the exception comes from, and nothing else is
// evaluated. A sub-expression that is only "not static" (eslint-utils' null) does not set it.
@[heap]
struct StvContext {
	no_scope  bool // getStaticValue without an initial scope: no identifier is static
	max_steps int  // a bound for tests on the sub-expressions one evaluation may visit (0: none)
mut:
	realm     JsRealm
	depth     int
	top       int // the greatest depth reached
	aborted   bool
	steps     int
	exhausted bool // the evaluation was aborted by `max_steps`
	memory    &StvMemory = unsafe { nil }
}

// StvMemory is what an evaluation keeps of the variables (by their index in the scope tree of the
// file) and the literals it has seen.
@[heap]
struct StvMemory {
mut:
	// What stv_mutated found for a variable without evaluating anything, which depends only on the
	// tree.
	mutated map[int]bool
	// The constants whose value took some steps.
	known map[int]StvKnown
	// The constants being evaluated, with the changes of the realm when each one started.
	running map[int]int
	// The RegExp of each literal, by the start of its node: always the same object.
	regexps map[u32]JsAny
}

// StvKnown is the value of a constant: another evaluation of its initializer would give the same one
// with other objects (js_copy), if what outlives an evaluation has not changed since.
struct StvKnown {
	result  StaticValue
	height  int // the levels below the identifier its evaluation reached
	changes int
}

// abort ends the evaluation: the value is not static.
fn (mut ctx StvContext) abort() StaticValue {
	ctx.aborted = true
	return StaticValue{}
}

fn (mut ctx StvContext) remember() &StvMemory {
	if ctx.memory == unsafe { nil } {
		ctx.memory = &StvMemory{}
	}
	return ctx.memory
}

// stv_max_depth bounds the recursion (nested expressions and constants that refer to constants).
// JavaScript's stack overflows (which eslint-utils catches: not static) after 624 levels of object
// literals or 4,999 constants in a row when V8 has not compiled getStaticValue, and after several
// times as many once it has, which depends on the files and the rules before: past those numbers
// ESLint itself gives one answer or the other. The levels do not fit in one stack here either:
// stv_eval goes on in the stack of a new thread. A constant that depends on itself never ends in
// JavaScript, and is told at once here (StvMemory.running).
const stv_max_depth = 12000

// stv_memory_steps: the value of a constant is kept when it took more than these.
const stv_memory_steps = 8

// stv_max_arguments is how many arguments a call with a spread may have: V8 pushes them on its
// stack, and a RangeError ends the evaluation. (In a rule, 124,827 to 124,918 fit, by what is on the
// stack before.)
const stv_max_arguments = 124850

fn stv_found(v JsAny) StaticValue {
	return StaticValue{
		found: true
		value: v
	}
}

// stv_units_string converts UTF-16 units to a V string (a lone surrogate becomes U+FFFD).
fn stv_units_string(units []u16) string {
	mut out := []u8{cap: units.len}
	mut i := 0
	for i < units.len {
		u := u32(units[i])
		i++
		if u < 0x80 {
			out << u8(u)
			continue
		}
		mut code := u
		if u >= 0xd800 && u <= 0xdfff {
			code = 0xfffd
			if u <= 0xdbff && i < units.len && units[i] >= 0xdc00 && units[i] <= 0xdfff {
				code = 0x10000 + ((u - 0xd800) << 10) + (u32(units[i]) - 0xdc00)
				i++
			}
		}
		if code < 0x800 {
			out << u8(0xc0 | (code >> 6))
		} else {
			if code < 0x10000 {
				out << u8(0xe0 | (code >> 12))
			} else {
				out << u8(0xf0 | (code >> 18))
				out << u8(0x80 | ((code >> 12) & 0x3f))
			}
			out << u8(0x80 | ((code >> 6) & 0x3f))
		}
		out << u8(0x80 | (code & 0x3f))
	}
	return out.bytestr()
}

// get_static_value ports getStaticValue(node, initialScope) on the ESTree view of `n`.
fn (mut c Checker) get_static_value(n C.vt_node) StaticValue {
	mut ctx := &StvContext{}
	return c.stv_eval_top(n, mut ctx)
}

// stv_eval_top evaluates a whole expression: it is not static if the evaluation was aborted.
fn (mut c Checker) stv_eval_top(n C.vt_node, mut ctx StvContext) StaticValue {
	result := c.stv_eval(n, mut ctx)
	return if ctx.aborted { StaticValue{} } else { result }
}

// get_static_value_bounded is get_static_value with a bound on the sub-expressions visited, for
// tests: it also says whether the bound was reached, and how many were visited.
fn (mut c Checker) get_static_value_bounded(n C.vt_node, max_steps int) (StaticValue, bool, int) {
	mut ctx := &StvContext{
		max_steps: max_steps
	}
	result := c.stv_eval_top(n, mut ctx)
	return result, ctx.exhausted, ctx.steps
}

// get_static_value_unscoped ports getStaticValue(node) without an initial scope: no identifier is
// static.
fn (mut c Checker) get_static_value_unscoped(n C.vt_node) StaticValue {
	mut ctx := &StvContext{
		no_scope: true
	}
	return c.stv_eval_top(n, mut ctx)
}

// js_any_string_value ports String(value); none where it throws.
fn js_any_string_value(v JsAny) ?string {
	mut r := JsRealm{}
	return r.string_value(v)
}

fn (mut r JsRealm) string_value(v JsAny) ?string {
	if v.kind == .symbol_ {
		return stv_units_string(stv_symbol_string(v))
	}
	return r.to_text(v)
}

// static_member_name ports getStaticMemberAccessValue: the static name of a MemberExpression's
// property or of the key of a property, method or field (a symbol is none, as it never equals a
// name). A value that is not a string is converted like String(value).
fn (mut c Checker) static_member_name(n C.vt_node) ?string {
	key, computed := stv_member_key(n)?
	if !computed {
		match node_kind(key) {
			'property_identifier', 'identifier', 'shorthand_property_identifier' {
				return c.identifier_name(key)
			}
			'private_property_identifier' {
				return c.text(key).trim_left('#')
			}
			else {}
		}
	}
	result := c.get_static_value(key)
	if !result.found || result.value.kind == .symbol_ {
		return none
	}
	return js_any_string_value(result.value)
}

// static_member_string is getStaticMemberAccessValue for the callers that compare it with names
// (`===`, `Set#has`): a value that is not a string never equals one, so it is none.
fn (mut c Checker) static_member_string(n C.vt_node) ?string {
	key, computed := stv_member_key(n)?
	if computed || node_kind(key) !in ['property_identifier', 'identifier',
		'shorthand_property_identifier', 'private_property_identifier'] {
		result := c.get_static_value(key)
		if !result.found || result.value.kind != .string_ {
			return none
		}
	}
	return c.static_member_name(n)
}

// is_static_member_access_of_value ports isStaticMemberAccessOfValue.
fn (mut c Checker) is_static_member_access_of_value(n C.vt_node, values []string) bool {
	name := c.static_member_string(n) or { return false }
	return name in values
}

// stv_member_key gives the property or key node of a member access, property, method or field,
// and whether it is computed (the expression inside a computed key).
fn stv_member_key(n C.vt_node) ?(C.vt_node, bool) {
	match node_kind(n) {
		'member_expression' {
			return node_field(n, 'property')?, false
		}
		'subscript_expression' {
			return node_field(n, 'index')?, true
		}
		'pair', 'pair_pattern' {
			return stv_key_node(node_field(n, 'key')?)
		}
		'method_definition', 'public_field_definition', 'method_signature',
		'property_signature', 'abstract_method_signature' {
			return stv_key_node(node_field(n, 'name')?)
		}
		'shorthand_property_identifier', 'shorthand_property_identifier_pattern' {
			return n, false
		}
		else {
			return none
		}
	}
}

fn stv_key_node(key C.vt_node) ?(C.vt_node, bool) {
	if node_kind(key) == 'computed_property_name' {
		return first_named(key)?, true
	}
	return key, false
}

// property_name ports getPropertyName(node, initialScope) of eslint-utils for a
// MemberExpression, Property, MethodDefinition or PropertyDefinition.
fn (mut c Checker) property_name(n C.vt_node) ?string {
	key, computed := stv_member_key(n)?
	if computed {
		return c.string_if_constant(key)
	}
	match node_kind(key) {
		'private_property_identifier' {
			return none
		}
		'string', 'number' {
			value := c.get_static_value(key)
			return js_any_string_value(value.value)
		}
		else {
			return c.identifier_name(key)
		}
	}
}

// string_if_constant ports getStringIfConstant: a regular expression literal V8 rejects is
// `/pattern/flags`, anything else String(getStaticValue).
fn (mut c Checker) string_if_constant(n C.vt_node) ?string {
	return c.stv_string_if_constant(n, false)
}

// string_if_constant_unscoped is getStringIfConstant without an initial scope, as
// getFunctionNameWithKind calls it: no identifier is static.
fn (mut c Checker) string_if_constant_unscoped(n C.vt_node) ?string {
	return c.stv_string_if_constant(n, true)
}

fn (mut c Checker) stv_string_if_constant(n C.vt_node, no_scope bool) ?string {
	node := unwrap_parens(n)
	mut ctx := &StvContext{
		no_scope: no_scope
	}
	result := c.stv_eval_top(node, mut ctx)
	if !result.found {
		return if node_kind(node) == 'regex' { c.text(node) } else { none }
	}
	return ctx.realm.string_value(result.value)
}

// stv_eval ports getStaticValueR: the operations table by ESTree node type.
fn (mut c Checker) stv_eval(n C.vt_node, mut ctx StvContext) StaticValue {
	if ctx.aborted {
		return StaticValue{}
	}
	ctx.steps++
	if ctx.max_steps > 0 && ctx.steps > ctx.max_steps {
		ctx.exhausted = true
		return ctx.abort()
	}
	if ctx.depth >= stv_max_depth {
		// JavaScript's stack overflows (a RangeError).
		return ctx.abort()
	}
	ctx.depth++
	if ctx.depth > ctx.top {
		ctx.top = ctx.depth
	}
	mut result := if ctx.realm.stack.is_low() {
		c.stv_eval_in_thread(n, mut ctx)
	} else {
		c.stv_eval_node(n, mut ctx)
	}
	ctx.depth--
	if ctx.aborted {
		return StaticValue{}
	}
	// A ChainExpression gives its expression's value without the `optional` mark.
	if result.optional && is_chain_element(n) && is_estree_chain_root(n) {
		result = StaticValue{
			found: result.found
			value: result.value
		}
	}
	return result
}

// StvJob is an evaluation that goes on in the stack of a new thread, which the current one waits
// for.
@[heap]
struct StvJob {
	node C.vt_node
mut:
	checker &Checker
	ctx     &StvContext
	result  StaticValue
}

fn stv_run_job(j &StvJob) {
	mut job := unsafe { j }
	job.ctx.realm.stack = job.ctx.realm.stack.start()
	job.result = job.checker.stv_eval_node(job.node, mut job.ctx)
}

fn (mut c Checker) stv_eval_in_thread(n C.vt_node, mut ctx StvContext) StaticValue {
	stack := ctx.realm.stack
	job := &StvJob{
		node:    n
		checker: unsafe { c }
		ctx:     unsafe { ctx }
	}
	t := spawn stv_run_job(job)
	t.wait()
	ctx.realm.stack = stack
	return job.result
}

fn (mut c Checker) stv_eval_node(n C.vt_node, mut ctx StvContext) StaticValue {
	match node_kind(n) {
		'parenthesized_expression', 'as_expression', 'satisfies_expression', 'non_null_expression',
		'instantiation_expression' {
			// Parentheses are not ESTree nodes; the TS wrappers give their expression's value.
			inner := first_named(n) or { return StaticValue{} }
			return c.stv_eval(inner, mut ctx)
		}
		'type_assertion', 'sequence_expression' {
			named := named_children(n)
			if named.len < 2 {
				return StaticValue{}
			}
			return c.stv_eval(named.last(), mut ctx)
		}
		'array' {
			elements := c.stv_array_elements(n, mut ctx) or { return StaticValue{} }
			return stv_found(js_new_array(elements))
		}
		'assignment_expression' {
			right := node_field(n, 'right') or { return StaticValue{} }
			return c.stv_eval(right, mut ctx)
		}
		'binary_expression' {
			return c.stv_binary(n, mut ctx)
		}
		'call_expression' {
			return c.stv_call(n, mut ctx)
		}
		'ternary_expression' {
			test := c.stv_eval(node_field(n, 'condition') or { return StaticValue{} }, mut
				ctx)
			if !test.found {
				return StaticValue{}
			}
			branch := if stv_to_boolean(test.value) { 'consequence' } else { 'alternative' }
			return c.stv_eval(node_field(n, branch) or { return StaticValue{} }, mut ctx)
		}
		// The value of a shorthand property (`{method}`) is an Identifier in ESTree.
		'identifier', 'undefined', 'shorthand_property_identifier' {
			return c.stv_identifier(n, mut ctx)
		}
		'string', 'number', 'true', 'false', 'null', 'regex' {
			return c.stv_literal(n, mut ctx)
		}
		'template_string' {
			return c.stv_template(n, mut ctx)
		}
		'member_expression', 'subscript_expression' {
			return c.stv_member(n, mut ctx)
		}
		'new_expression' {
			return c.stv_new(n, mut ctx)
		}
		'object' {
			return c.stv_object(n, mut ctx)
		}
		'unary_expression' {
			return c.stv_unary(n, mut ctx)
		}
		else {
			return StaticValue{}
		}
	}
}

// stv_identifier ports the Identifier operation: a builtin global (a variable without
// definitions whose name is one of builtinNames) or a constant variable (one Variable definition,
// `const` or never written after its initializer, with an identifier name), whose initializer is
// evaluated; an object value is not static if a reference mutates one of its properties.
fn (mut c Checker) stv_identifier(n C.vt_node, mut ctx StvContext) StaticValue {
	if ctx.no_scope {
		return StaticValue{}
	}
	tree := c.stv_scope_tree(n)
	name := c.identifier_name(n)
	v := tree.find_variable(tree.global_scope(), name, node_start(n))
	if v < 0 {
		return StaticValue{}
	}
	variable := tree.variables[v]
	if variable.defs.len == 0 {
		builtin := stv_builtin_global(name) or { return StaticValue{} }
		return stv_found(builtin)
	}
	if variable.defs.len != 1 {
		return StaticValue{}
	}
	def := variable.defs[0]
	if def.kind != .variable || (def.parent_kind != 'const' && !stv_effectively_const(tree, variable)) {
		return StaticValue{}
	}
	id := def.decl_id or { return StaticValue{} }
	if node_kind(id) != 'identifier' {
		return StaticValue{}
	}
	init_node := def.init or { return StaticValue{} }
	if node_kind(init_node) in ['string', 'number', 'true', 'false', 'null'] {
		return c.stv_eval(init_node, mut ctx)
	}
	mut memory := ctx.remember()
	if known := memory.known[v] {
		if known.changes == ctx.realm.changes {
			if ctx.depth + known.height > stv_max_depth {
				return ctx.abort()
			}
			return stv_known_value(known)
		}
	}
	changes := ctx.realm.changes
	if started := memory.running[v] {
		if started == changes {
			// Its value depends on itself: JavaScript's stack overflows.
			return ctx.abort()
		}
	}
	steps := ctx.steps
	top := ctx.top
	ctx.top = ctx.depth
	memory.running[v] = changes
	mut result := c.stv_eval(init_node, mut ctx)
	if result.found && stv_is_object(result.value) && result.value.kind != .function_
		&& c.stv_mutated(tree, v, variable, mut ctx) {
		result = StaticValue{}
	}
	memory.running.delete(v)
	height := ctx.top - ctx.depth
	if top > ctx.top {
		ctx.top = top
	}
	if ctx.aborted {
		return StaticValue{}
	}
	if ctx.steps - steps > stv_memory_steps && ctx.realm.changes == changes {
		known := StvKnown{
			result:  result
			height:  height
			changes: changes
		}
		memory.known[v] = known
		return stv_known_value(known)
	}
	return result
}

fn stv_known_value(known StvKnown) StaticValue {
	if known.result.value.object == unsafe { nil } {
		return known.result
	}
	mut copies := &JsCopies{}
	return StaticValue{
		...known.result
		value: js_copy(known.result.value, mut copies)
	}
}

// stv_mutated is stv_has_mutation_in_property for the variable of index `v`, kept for the rest of
// the evaluation when finding it evaluated nothing (no method name to compute): the answer then
// depends only on the tree, and a constant used again (`const b = [a, a]`) does not look at the
// parents of every reference of `a` at each use.
fn (mut c Checker) stv_mutated(tree &ScopeTree, v int, variable ScopeVariable, mut ctx StvContext) bool {
	mut memory := ctx.remember()
	if known := memory.mutated[v] {
		return known
	}
	steps := ctx.steps
	mutated := c.stv_has_mutation_in_property(tree, variable, mut ctx)
	if ctx.steps == steps && !ctx.aborted {
		memory.mutated[v] = mutated
	}
	return mutated
}

// stv_scope_tree is the scope tree of the file of `n`: the one the checker keeps (scope_tree
// builds it once per file, from the root), so that only the first identifier of a file climbs to
// the root (ts_node_parent descends from the root at every step).
fn (mut c Checker) stv_scope_tree(n C.vt_node) &ScopeTree {
	if c.file_scopes != unsafe { nil } {
		return c.file_scopes
	}
	mut root := n
	for {
		root = node_parent(root) or { break }
	}
	return c.scope_tree(root)
}

// stv_effectively_const ports isEffectivelyConst: one initializing write and only reads.
fn stv_effectively_const(tree &ScopeTree, variable ScopeVariable) bool {
	mut inits := 0
	mut reads := 0
	for r in variable.references {
		reference := tree.references[r]
		if reference.init {
			inits++
		} else if reference.is_read_only() {
			reads++
		}
	}
	return inits == 1 && reads + inits == variable.references.len
}

// stv_has_mutation_in_property ports hasMutationInProperty: a reference that, after the member
// accesses around it, is assigned, updated, or the callee of a mutating array method.
fn (mut c Checker) stv_has_mutation_in_property(tree &ScopeTree, variable ScopeVariable, mut ctx StvContext) bool {
	for r in variable.references {
		mut node := tree.references[r].identifier
		for {
			parent := estree_parent(node) or { break }
			if !is_member(parent) {
				break
			}
			node = parent
			// The ESTree parent of an optional chain is its ChainExpression.
			if is_estree_chain_root(node) {
				break
			}
		}
		if is_chain_element(node) && is_estree_chain_root(node) {
			continue
		}
		parent := estree_parent(node) or { continue }
		match node_kind(parent) {
			'assignment_expression', 'augmented_assignment_expression' {
				left := unwrap_parens(node_field(parent, 'left') or { continue })
				if node_key(left) == node_key(node) && node_kind(left) == node_kind(node) {
					return true
				}
			}
			'update_expression' {
				argument := unwrap_parens(node_field(parent, 'argument') or { continue })
				if node_key(argument) == node_key(node) && node_kind(argument) == node_kind(node) {
					return true
				}
			}
			'call_expression' {
				callee := unwrap_parens(node_field(parent, 'function') or { continue })
				args := node_field(parent, 'arguments') or { continue }
				if node_kind(args) != 'arguments' || !is_member(node)
					|| node_key(callee) != node_key(node) || node_kind(callee) != node_kind(node) {
					continue
				}
				key := c.stv_member_property(node, mut ctx) or {
					if ctx.aborted {
						// Evaluating the name of the method throws: so does the whole evaluation.
						return true
					}
					// A name that is not static is not the name of a mutating method.
					continue
				}
				if key.kind == .string_ && js_string_text(key) in ['copyWithin', 'fill', 'pop',
					'push', 'reverse', 'shift', 'sort', 'splice', 'unshift'] {
					return true
				}
			}
			else {}
		}
	}
	return false
}

// stv_builtin_global is the value of a global of eslint-utils' builtinNames.
fn stv_builtin_global(name string) ?JsAny {
	return match name {
		'undefined' { js_any_undefined() }
		'NaN' { js_any_number(math.nan()) }
		'Infinity' { js_any_number(math.inf(1)) }
		'Array', 'ArrayBuffer', 'BigInt', 'BigInt64Array', 'BigUint64Array', 'Boolean', 'DataView',
		'Date', 'decodeURI', 'decodeURIComponent', 'encodeURI', 'encodeURIComponent', 'escape',
		'Float32Array', 'Float64Array', 'Function', 'Int16Array', 'Int32Array', 'Int8Array',
		'isFinite', 'isNaN', 'isPrototypeOf', 'JSON', 'Map', 'Math', 'Number', 'Object',
		'parseFloat', 'parseInt', 'Promise', 'Proxy', 'Reflect', 'RegExp', 'Set', 'String',
		'Symbol', 'Uint16Array', 'Uint32Array', 'Uint8Array', 'Uint8ClampedArray', 'unescape',
		'WeakMap', 'WeakSet' {
			js_table_value(js_table().by_name[name])
		}
		else { none }
	}
}

// stv_literal ports the Literal operation with typescript-estree's values: a regular expression
// is a RegExp only if V8 accepts it (otherwise its value is null and it is not static).
fn (mut c Checker) stv_literal(n C.vt_node, mut ctx StvContext) StaticValue {
	match node_kind(n) {
		'string' {
			quoted := c.text(n)
			if quoted.len < 2 {
				return StaticValue{}
			}
			units := cooked_units(quoted[1..quoted.len - 1], false) or { return StaticValue{} }
			return stv_found(js_any_string(units))
		}
		'number' {
			text := c.text(n).replace('_', '')
			if text.ends_with('n') {
				value := integer_literal(text[..text.len - 1]) or { return StaticValue{} }
				return stv_found(js_any_bigint(value))
			}
			value := if small := small_decimal_literal(text) {
				small
			} else if is_integer_literal(text) {
				integer_to_f64(integer_literal(text) or { return StaticValue{} })
			} else {
				js_atof64(text) or { return StaticValue{} }
			}
			return stv_found(js_any_number(value))
		}
		'true', 'false' {
			return stv_found(js_any_bool(node_kind(n) == 'true'))
		}
		'null' {
			return stv_found(js_any_null())
		}
		else {
			mut memory := ctx.remember()
			if known := memory.regexps[node_start(n)] {
				return stv_found(known)
			}
			pattern := node_field(n, 'pattern') or { return StaticValue{} }
			flags := if f := node_field(n, 'flags') { c.text(f) } else { '' }
			re := jsregexp.regexp_new(utf16_units(c.text(pattern)), flags) or { return StaticValue{} }
			value := js_new_regexp(re)
			unsafe {
				mut o := value.object
				o.shared = true
			}
			memory.regexps[node_start(n)] = value
			return stv_found(value)
		}
	}
}

// stv_quasis gives the raw texts of the parts of a template between its substitutions, and the
// substitution expressions.
fn (c &Checker) stv_quasis(n C.vt_node) ([]string, []C.vt_node) {
	mut raws := []string{}
	mut expressions := []C.vt_node{}
	mut start := node_start(n) + 1
	for child in children(n) {
		if node_kind(child) == 'template_substitution' {
			raws << c.src[start..node_start(child)]
			start = node_end(child)
			expressions << first_named(child) or { child }
		}
	}
	raws << c.src[start..node_end(n) - 1]
	return raws, expressions
}

// stv_template ports TemplateLiteral: the cooked parts joined with the values as strings.
fn (mut c Checker) stv_template(n C.vt_node, mut ctx StvContext) StaticValue {
	raws, expressions := c.stv_quasis(n)
	values := c.stv_values(expressions, mut ctx) or { return StaticValue{} }
	mut value := js_any_string(cooked_units(raws[0], true) or { return StaticValue{} })
	for i, v in values {
		value = ctx.realm.binary('+', value, v) or { return ctx.abort() }
		if raws[i + 1] != '' {
			cooked := cooked_units(raws[i + 1], true) or { return StaticValue{} }
			value = js_concat(value, js_any_string(cooked)) or { return ctx.abort() }
		}
	}
	return stv_found(value)
}

// stv_values ports getElementValues on expressions (no holes nor spreads).
fn (mut c Checker) stv_values(nodes []C.vt_node, mut ctx StvContext) ?[]JsAny {
	mut out := []JsAny{cap: nodes.len}
	for node in nodes {
		v := c.stv_eval(node, mut ctx)
		if !v.found {
			return none
		}
		out << v.value
	}
	return out
}

// stv_add_element is what getElementValues does with an element that is not a hole.
fn (mut c Checker) stv_add_element(node C.vt_node, mut out []JsAny, mut ctx StvContext) ? {
	spread := node_kind(node) == 'spread_element'
	v := c.stv_eval(if spread { first_named(node)? } else { node }, mut ctx)
	if !v.found {
		return none
	}
	if !spread {
		out << v.value
		return
	}
	// What is not iterable throws, and so do too many arguments for `push`.
	values := ctx.realm.iterate(v.value) or {
		ctx.aborted = true
		return none
	}
	if values.len > stv_max_arguments {
		ctx.aborted = true
		return none
	}
	out << values
}

// stv_arguments ports getElementValues on the arguments of a call.
fn (mut c Checker) stv_arguments(nodes []C.vt_node, mut ctx StvContext) ?[]JsAny {
	mut out := []JsAny{cap: nodes.len}
	for node in nodes {
		c.stv_add_element(node, mut out, mut ctx)?
	}
	return out
}

// stv_array_elements ports getElementValues on the elements of an array. At a hole, the list gets
// the length of the elements of the literal up to it, so that after a spread it may lose elements or
// get more holes (`[...'abc', , 1]` is `['a', 'b', 1]`).
fn (mut c Checker) stv_array_elements(n C.vt_node, mut ctx StvContext) ?[]JsAny {
	mut out := []JsAny{}
	mut index := 0
	mut expect_element := true
	for child in children(n) {
		kind := node_kind(child)
		if kind == ',' {
			if expect_element {
				index++
				if out.len > index {
					out.trim(index)
				}
				for out.len < index {
					out << js_any_hole()
				}
			}
			expect_element = true
			continue
		}
		if !C.vt_node_is_named(child) || kind == 'comment' {
			continue
		}
		index++
		c.stv_add_element(child, mut out, mut ctx)?
		expect_element = false
	}
	return out
}

// stv_object ports ObjectExpression: init properties with static keys and values, and spreads.
// eslint-utils defines every property with an assignment, so a `__proto__` key calls the setter of
// Object.prototype in any form (computed and shorthand too).
fn (mut c Checker) stv_object(n C.vt_node, mut ctx StvContext) StaticValue {
	object := js_new_object()
	for prop in named_children(n) {
		match node_kind(prop) {
			'pair' {
				key := c.stv_property_key(node_field(prop, 'key') or { return StaticValue{} }, mut
					ctx)
				value := c.stv_eval(node_field(prop, 'value') or { return StaticValue{} }, mut
					ctx)
				if !key.found || !value.found {
					return StaticValue{}
				}
				name := ctx.realm.to_key(key.value) or { return ctx.abort() }
				ctx.realm.put(object, name, value.value) or { return ctx.abort() }
			}
			'shorthand_property_identifier' {
				value := c.stv_eval(prop, mut ctx)
				if !value.found {
					return StaticValue{}
				}
				ctx.realm.put(object, c.identifier_name(prop), value.value) or { return ctx.abort() }
			}
			'spread_element' {
				arg := c.stv_eval(first_named(prop) or { return StaticValue{} }, mut ctx)
				if !arg.found {
					return StaticValue{}
				}
				if !stv_is_nullish(arg.value) {
					from := js_to_object(arg.value) or { return ctx.abort() }
					ctx.realm.assign(object, from) or { return ctx.abort() }
				}
			}
			else {
				// Methods, getters and setters are not static.
				return StaticValue{}
			}
		}
	}
	return stv_found(object)
}

// stv_property_key ports getStaticPropertyNameValue for a Property: its name, String(value) of a
// literal key, or the value of a computed key.
fn (mut c Checker) stv_property_key(key C.vt_node, mut ctx StvContext) StaticValue {
	match node_kind(key) {
		'property_identifier' {
			return stv_found(js_any_text(c.identifier_name(key)))
		}
		'computed_property_name' {
			return c.stv_eval(first_named(key) or { return StaticValue{} }, mut ctx)
		}
		else {
			// A string or a number: its String(value).
			v := c.stv_eval(key, mut ctx)
			if !v.found {
				return v
			}
			return stv_found(ctx.realm.to_string(v.value) or { return ctx.abort() })
		}
	}
}

// stv_member ports MemberExpression.
fn (mut c Checker) stv_member(n C.vt_node, mut ctx StvContext) StaticValue {
	property := node_field(n, if node_kind(n) == 'member_expression' { 'property' } else { 'index' }) or {
		return StaticValue{}
	}
	if node_kind(property) == 'private_property_identifier' {
		return StaticValue{}
	}
	object := c.stv_eval(node_field(n, 'object') or { return StaticValue{} }, mut ctx)
	if !object.found {
		return StaticValue{}
	}
	if stv_is_nullish(object.value) && (object.optional || is_optional_element(n)) {
		return StaticValue{
			found:    true
			value:    js_any_undefined()
			optional: true
		}
	}
	key := c.stv_member_property(n, mut ctx) or { return StaticValue{} }
	is_getter := ctx.realm.is_getter(object.value, key) or { return ctx.abort() }
	if is_getter && !ctx.realm.is_getter_allowed(object.value, key) {
		return StaticValue{}
	}
	return stv_found(ctx.realm.read(object.value, key) or { return ctx.abort() })
}

// read is `object[key]`.
fn (mut r JsRealm) read(object JsAny, key JsAny) ?JsAny {
	if stv_is_nullish(object) {
		return none
	}
	return r.get(object, r.to_key(key)?)
}

// is_getter ports isGetter: the property of an object or of its prototypes has a getter. The key is
// converted for each of them, as Object.getOwnPropertyDescriptor does.
fn (mut r JsRealm) is_getter(object JsAny, key JsAny) ?bool {
	if !stv_is_object(object) {
		return false
	}
	mut name := r.to_key(key)?
	mut ref := js_ref(object)
	for {
		if slot := r.own(ref, name) {
			return slot.accessor != unsafe { nil } && slot.accessor.getter.kind == .function_
		}
		ref = r.proto(ref)
		if ref.is_null() {
			return false
		}
		if stv_is_object(key) {
			name = r.to_key(key)?
		}
	}
	return false
}

// is_getter_allowed ports the use of getterAllowed: a getter of Map, RegExp or Set by its name (a
// string: `re[['source']]` is not one of them) on what is an instance of the class.
fn (mut r JsRealm) is_getter_allowed(object JsAny, key JsAny) bool {
	if key.kind != .string_ {
		return false
	}
	return match js_string_text(key) {
		'size' {
			r.inherits(object, 'Map.prototype') || r.inherits(object, 'Set.prototype')
		}
		'dotAll', 'flags', 'global', 'hasIndices', 'ignoreCase', 'multiline', 'source', 'sticky',
		'unicode' {
			r.inherits(object, 'RegExp.prototype')
		}
		else {
			false
		}
	}
}

// inherits is `object instanceof` the class of a builtin prototype.
fn (mut r JsRealm) inherits(object JsAny, prototype string) bool {
	wanted := js_builtin_ref(prototype)
	mut ref := r.proto(js_ref(object))
	for !ref.is_null() {
		if js_same_ref(ref, wanted) {
			return true
		}
		ref = r.proto(ref)
	}
	return false
}

// stv_member_property ports getStaticPropertyNameValue for a MemberExpression.
fn (mut c Checker) stv_member_property(n C.vt_node, mut ctx StvContext) ?JsAny {
	if node_kind(n) == 'subscript_expression' {
		v := c.stv_eval(node_field(n, 'index')?, mut ctx)
		if !v.found {
			return none
		}
		return v.value
	}
	return js_any_text(c.identifier_name(node_field(n, 'property')?))
}

// stv_new ports NewExpression.
fn (mut c Checker) stv_new(n C.vt_node, mut ctx StvContext) StaticValue {
	callee := c.stv_eval(node_field(n, 'constructor') or { return StaticValue{} }, mut ctx)
	mut args := []JsAny{}
	if arguments := node_field(n, 'arguments') {
		args = c.stv_arguments(named_children(arguments), mut ctx) or { return StaticValue{} }
	}
	if !callee.found || js_call_rule(callee.value) != .allowed {
		return StaticValue{}
	}
	if args.len > stv_max_arguments {
		return ctx.abort()
	}
	return stv_found(ctx.realm.construct(callee.value, args, callee.value) or { return ctx.abort() })
}

// stv_call ports CallExpression and, for a tagged template, TaggedTemplateExpression.
fn (mut c Checker) stv_call(n C.vt_node, mut ctx StvContext) StaticValue {
	function := node_field(n, 'function') or { return StaticValue{} }
	args_node := node_field(n, 'arguments') or { return StaticValue{} }
	if node_kind(args_node) == 'template_string' {
		return c.stv_tagged_template(function, args_node, mut ctx)
	}
	args := c.stv_arguments(named_children(args_node), mut ctx) or { return StaticValue{} }
	optional_call := is_optional_element(n)
	callee := unwrap_parens(function)
	// `(a?.b)()`: the parentheses end the chain, so the callee is a ChainExpression and not a
	// MemberExpression: the function is called without a receiver.
	parenthesized_chain := node_key(callee) != node_key(function) && is_chain_element(callee)
		&& is_estree_chain_root(callee)
	if node_kind(callee) in ['member_expression', 'subscript_expression'] && !parenthesized_chain {
		property := node_field(callee, if node_kind(callee) == 'member_expression' {
			'property'
		} else {
			'index'
		}) or { return StaticValue{} }
		if node_kind(property) == 'private_property_identifier' {
			return StaticValue{}
		}
		object := c.stv_eval(node_field(callee, 'object') or { return StaticValue{} }, mut
			ctx)
		if !object.found {
			return StaticValue{}
		}
		if stv_is_nullish(object.value) && (object.optional || optional_call) {
			return StaticValue{
				found:    true
				value:    js_any_undefined()
				optional: true
			}
		}
		key := c.stv_member_property(callee, mut ctx) or { return StaticValue{} }
		// `receiver[methodName]` is read again for each use of it.
		mut method := ctx.realm.read(object.value, key) or { return ctx.abort() }
		if js_call_rule(method) == .allowed {
			method = ctx.realm.read(object.value, key) or { return ctx.abort() }
			return ctx.stv_call_value(method, object.value, args)
		}
		method = ctx.realm.read(object.value, key) or { return ctx.abort() }
		if js_call_rule(method) == .pass_through {
			return stv_found(js_arg(args, 0))
		}
		return StaticValue{}
	}
	f := c.stv_eval(function, mut ctx)
	if !f.found {
		return StaticValue{}
	}
	if stv_is_nullish(f.value) && optional_call {
		return StaticValue{
			found:    true
			value:    js_any_undefined()
			optional: true
		}
	}
	return match js_call_rule(f.value) {
		.allowed { ctx.stv_call_value(f.value, js_any_undefined(), args) }
		.pass_through { stv_found(js_arg(args, 0)) }
		.none_ { StaticValue{} }
	}
}

fn (mut ctx StvContext) stv_call_value(f JsAny, this JsAny, args []JsAny) StaticValue {
	if args.len > stv_max_arguments {
		return ctx.abort()
	}
	return stv_found(ctx.realm.call(f, this, args) or { return ctx.abort() })
}

// stv_tagged_template ports TaggedTemplateExpression: only String.raw.
fn (mut c Checker) stv_tagged_template(tag C.vt_node, template C.vt_node, mut ctx StvContext) StaticValue {
	tag_value := c.stv_eval(tag, mut ctx)
	raws, expressions := c.stv_quasis(template)
	values := c.stv_values(expressions, mut ctx) or { return StaticValue{} }
	if !tag_value.found || js_function_name(tag_value.value) != 'String.raw' {
		return StaticValue{}
	}
	mut out := js_any_string([]u16{})
	for i, raw in raws {
		text := js_any_text(raw.replace('\r\n', '\n').replace('\r', '\n'))
		out = js_concat(out, text) or { return ctx.abort() }
		if i < values.len {
			value := ctx.realm.to_string(values[i]) or { return ctx.abort() }
			out = js_concat(out, value) or { return ctx.abort() }
		}
	}
	return stv_found(out)
}

// stv_unary ports UnaryExpression.
fn (mut c Checker) stv_unary(n C.vt_node, mut ctx StvContext) StaticValue {
	operator := operator_of(n)
	if operator == 'delete' {
		return StaticValue{}
	}
	if operator == 'void' {
		return stv_found(js_any_undefined())
	}
	arg := c.stv_eval(node_field(n, 'argument') or { return StaticValue{} }, mut ctx)
	if !arg.found {
		return StaticValue{}
	}
	v := arg.value
	return match operator {
		'-' { stv_found(ctx.realm.negate(v) or { return ctx.abort() }) }
		'+' { stv_found(js_any_number(ctx.realm.to_number(v) or { return ctx.abort() })) }
		'!' { stv_found(js_any_bool(!stv_to_boolean(v))) }
		'~' { stv_found(ctx.realm.complement(v) or { return ctx.abort() }) }
		'typeof' { stv_found(js_any_text(stv_typeof(v))) }
		else { StaticValue{} }
	}
}

// stv_binary ports LogicalExpression and BinaryExpression.
fn (mut c Checker) stv_binary(n C.vt_node, mut ctx StvContext) StaticValue {
	operator := operator_of(n)
	left_node := node_field(n, 'left') or { return StaticValue{} }
	right_node := node_field(n, 'right') or { return StaticValue{} }
	if operator in ['&&', '||', '??'] {
		left := c.stv_eval(left_node, mut ctx)
		if !left.found {
			return StaticValue{}
		}
		truthy := stv_to_boolean(left.value)
		if (operator == '||' && truthy) || (operator == '&&' && !truthy)
			|| (operator == '??' && !stv_is_nullish(left.value)) {
			return left
		}
		return c.stv_eval(right_node, mut ctx)
	}
	if operator in ['in', 'instanceof'] {
		return StaticValue{}
	}
	left := c.stv_eval(left_node, mut ctx)
	right := c.stv_eval(right_node, mut ctx)
	if !left.found || !right.found {
		return StaticValue{}
	}
	return stv_found(ctx.realm.binary(operator, left.value, right.value) or { return ctx.abort() })
}

// stv_js_value converts a primitive to the JsValue of js_values.v; none for a symbol.
fn stv_js_value(v JsAny) ?JsValue {
	return match v.kind {
		.undefined_, .hole_ {
			JsValue{
				kind: .undefined_
			}
		}
		.null_ {
			JsValue{
				kind: .null_
			}
		}
		.boolean_ {
			JsValue{
				kind:    .boolean_
				boolean: v.boolean
			}
		}
		.number_ {
			JsValue{
				kind:   .number_
				number: v.number
			}
		}
		.string_ {
			JsValue{
				kind: .string_
				text: js_string_text(v)
			}
		}
		.bigint_ {
			JsValue{
				kind: .bigint_
				text: js_bigint_text(v)
			}
		}
		else { none }
	}
}

// stv_call_allowed are the functions of eslint-utils' callAllowed, by the names veslint gives them
// (rules/rules_test.v checks the list against eslint-utils' own): the only ones a CallExpression or a
// NewExpression calls. Calling any other value is not static, without an exception.
const stv_call_allowed = ['Array.isArray', 'Array.of', 'Array.prototype.at', 'Array.prototype.concat',
	'Array.prototype.entries', 'Array.prototype.every', 'Array.prototype.filter', 'Array.prototype.find',
	'Array.prototype.findIndex', 'Array.prototype.flat', 'Array.prototype.includes',
	'Array.prototype.indexOf', 'Array.prototype.join', 'Array.prototype.keys',
	'Array.prototype.lastIndexOf', 'Array.prototype.slice', 'Array.prototype.some',
	'Array.prototype.toString', 'Array.prototype.values', 'BigInt', 'Boolean', 'Date', 'Date.parse',
	'decodeURI', 'decodeURIComponent', 'encodeURI', 'encodeURIComponent', 'escape', 'isFinite',
	'isNaN', 'isPrototypeOf', 'Map', 'Map.prototype.entries', 'Map.prototype.get', 'Map.prototype.has',
	'Map.prototype.keys', 'Map.prototype.values', 'Math.abs', 'Math.acos', 'Math.acosh', 'Math.asin',
	'Math.asinh', 'Math.atan', 'Math.atanh', 'Math.atan2', 'Math.ceil', 'Math.cbrt', 'Math.expm1',
	'Math.clz32', 'Math.cos', 'Math.cosh', 'Math.exp', 'Math.floor', 'Math.fround', 'Math.hypot',
	'Math.imul', 'Math.log', 'Math.log1p', 'Math.log2', 'Math.log10', 'Math.max', 'Math.min', 'Math.pow',
	'Math.round', 'Math.sign', 'Math.sin', 'Math.sinh', 'Math.sqrt', 'Math.tan', 'Math.tanh',
	'Math.trunc', 'Math.f16round', 'Number', 'Number.isFinite', 'Number.isNaN', 'parseFloat', 'parseInt',
	'Number.prototype.toExponential', 'Number.prototype.toFixed', 'Number.prototype.toPrecision',
	'Number.prototype.toString', 'Object', 'Object.entries', 'Object.is', 'Object.isExtensible',
	'Object.isFrozen', 'Object.isSealed', 'Object.keys', 'Object.values', 'RegExp', 'Set',
	'Set.prototype.entries', 'Set.prototype.has', 'Set.prototype.values', 'String',
	'String.fromCharCode', 'String.fromCodePoint', 'String.raw', 'String.prototype.at',
	'String.prototype.charAt', 'String.prototype.charCodeAt', 'String.prototype.codePointAt',
	'String.prototype.concat', 'String.prototype.endsWith', 'String.prototype.includes',
	'String.prototype.indexOf', 'String.prototype.lastIndexOf', 'String.prototype.normalize',
	'String.prototype.padEnd', 'String.prototype.padStart', 'String.prototype.slice',
	'String.prototype.startsWith', 'String.prototype.substr', 'String.prototype.substring',
	'String.prototype.toLowerCase', 'String.prototype.toString', 'String.prototype.toUpperCase',
	'String.prototype.trim', 'String.prototype.trimEnd', 'String.prototype.trimStart', 'Symbol.for',
	'Symbol.keyFor', 'unescape']

// stv_call_pass_through are the functions of its callPassThrough: not called, their first
// argument is the value.
const stv_call_pass_through = ['Object.freeze', 'Object.preventExtensions', 'Object.seal']
