module rules

import estree
import time
import tsgo { TypeResponse }

// Port of the `unicorn/prefer-path2d` rule of eslint-plugin-unicorn 81.0.2 (it has no options and no
// fix). What the source calls canvasContext, nonCanvasContext, nullishContext and unknown are .target,
// .non_target, .nullish and .unknown of UnbKind here.

const unevp2d_messages = {
	'prefer-path2d': 'Prefer reusing a `Path2D` object instead of rebuilding the canvas path in repeated draws.'
}

const unevp2d_context_types = ['CanvasRenderingContext2D', 'OffscreenCanvasRenderingContext2D']

const unevp2d_builders = ['moveTo', 'lineTo', 'bezierCurveTo', 'quadraticCurveTo', 'arc', 'arcTo',
	'ellipse', 'rect', 'roundRect', 'closePath']

const unevp2d_consumers = ['fill', 'stroke', 'clip', 'isPointInPath', 'isPointInStroke']

const unevp2d_repeated_callbacks = ['requestAnimationFrame', 'setInterval']

const unevp2d_global_objects = ['globalThis', 'self', 'window']

const unevp2d_non_canvas_annotations = [estree.NodeType.ts_big_int_keyword, .ts_boolean_keyword,
	.ts_never_keyword, .ts_number_keyword, .ts_string_keyword, .ts_symbol_keyword, .ts_void_keyword,
	.ts_literal_type, .ts_type_literal, .ts_function_type, .ts_constructor_type, .ts_any_keyword,
	.ts_unknown_keyword, .ts_array_type, .ts_tuple_type]

// Unevp2dContext is what the checks need from the rule: the file and its counters.
struct Unevp2dContext {
	root     C.vt_node
	abs_path string
mut:
	stats &Stats
}

// Unevp2dCall is a call of a named function, `variable` in the scope tree.
struct Unevp2dCall {
	variable int
	repeated bool
}

// Unevp2dPathCall is a call of a method of the current path of a canvas context: `variable` is the
// one of the receiver and `region` the loop it is in, -1 for none.
struct Unevp2dPathCall {
	node        int
	receiver    int
	variable    int
	is_builder  bool
	is_consumer bool
	is_boundary bool
	region      int
}

// Unevp2dInfo is what a function (or the program) does.
struct Unevp2dInfo {
mut:
	calls      []Unevp2dCall
	path_calls []Unevp2dPathCall
	repeated   bool
	variables  []int
}

struct Unevp2dFrame {
	info int
mut:
	regions []int
}

// Unevp2dGroup are the calls that draw one path.
struct Unevp2dGroup {
	receiver int
	variable int
	region   int
mut:
	builders  []Unevp2dPathCall
	consumers []Unevp2dPathCall
	closed    bool
}

fn (mut c Checker) lint_unicorn_prefer_path2d(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	mut builders, mut consumers := 0, 0
	for node in 0 .. t.nodes.len {
		if t.typ(node) == .call_expression {
			stats.checked++
			method := unevp2d_method(t, node)
			if method in unevp2d_builders {
				builders++
			} else if method in unevp2d_consumers {
				consumers++
			}
		}
	}
	// Without two builders and a consumer there is no problem.
	if builders < 2 || consumers == 0 {
		stats.eval_ms += ms(sw.elapsed())
		return findings
	}
	mut ctx := &Unevp2dContext{
		root:     root
		abs_path: abs_path
		stats:    unsafe { &stats }
	}
	infos := c.unevp2d_infos(t, mut ctx)
	repeated_infos := unevp2d_repeated_infos(infos)
	for i, info in infos {
		for group in c.unevp2d_groups(t, info.path_calls) {
			relevant_builders := group.builders.filter(repeated_infos[i] || it.region >= 0)
			if relevant_builders.len < 2
				|| !group.consumers.any(repeated_infos[i] || it.region >= 0) {
				continue
			}
			callee := t.node(relevant_builders[0].node, .callee) or { continue }
			findings << Finding{
				stmt:       c.es_tree_position(t, t.node(callee, .property) or { continue })
				message_id: 'prefer-path2d'
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unevp2d_method is the name of the method of a call the path checks take: neither the call nor the
// member is optional, and the member is not computed. '' for the other ones.
fn unevp2d_method(t &estree.EsTree, call int) string {
	if !un_is_type(t, call, .call_expression) || (t.flag(call, .optional) or { false }) {
		return ''
	}
	callee := t.node(call, .callee) or { return '' }
	if t.typ(callee) != .member_expression || (t.flag(callee, .optional) or { false })
		|| (t.flag(callee, .computed) or { false }) {
		return ''
	}
	property := t.node(callee, .property) or { return '' }
	return if t.typ(property) == .identifier {
		t.string_of(property, .name) or { '' }
	} else {
		''
	}
}

// unevp2d_infos does the traversal of the rule: what the program (the first one) and each function
// do.
fn (mut c Checker) unevp2d_infos(t &estree.EsTree, mut ctx Unevp2dContext) []Unevp2dInfo {
	mut infos := [Unevp2dInfo{}]
	mut frames := [Unevp2dFrame{}]
	mut next_region := 0
	for step in t.steps() {
		node := step.node
		if unb_is_function(t, node) {
			if step.leave {
				frames.pop()
				continue
			}
			frames << Unevp2dFrame{
				info: infos.len
			}
			infos << Unevp2dInfo{
				variables: c.unevp2d_function_variables(t, node, ctx)
				repeated:  c.unevp2d_is_repeated_callback(t, node, ctx)
			}
			continue
		}
		top := frames.len - 1
		current := frames[top].info
		match t.typ(node) {
			.for_statement, .for_in_statement, .for_of_statement, .while_statement,
			.do_while_statement {
				if step.leave {
					frames[top].regions.pop()
				} else {
					frames[top].regions << next_region
					next_region++
				}
			}
			.call_expression {
				if step.leave {
					continue
				}
				mut region := -1
				if frames[top].regions.len > 0 {
					region = frames[top].regions.last()
				}
				is_scheduler := c.unevp2d_is_repeated_scheduler(t, node, ctx)
				callee := t.node(node, .callee) or { continue }
				variable := c.unb_find_variable(ctx.root, t, callee)
				if variable >= 0 {
					infos[current].calls << Unevp2dCall{
						variable: variable
						repeated: region >= 0 || is_scheduler
					}
				}
				if is_scheduler {
					call_arguments := t.list(node, .arguments) or { []int{} }
					if call_arguments.len > 0 {
						callback := c.unb_find_variable(ctx.root, t, call_arguments[0])
						if callback >= 0 {
							infos[current].calls << Unevp2dCall{
								variable: callback
								repeated: true
							}
						}
					}
				}
				if path_call := c.unevp2d_path_call(t, node, region, mut ctx) {
					infos[current].path_calls << path_call
				}
			}
			else {}
		}
	}
	return infos
}

// unevp2d_is_fill_rule ports isFillRule.
fn unevp2d_is_fill_rule(t &estree.EsTree, node int) bool {
	return (un_static_string_value(t, node) or { '' }) in ['nonzero', 'evenodd']
}

// unevp2d_uses_current_path ports isCurrentPathConsumerCall.
fn unevp2d_uses_current_path(t &estree.EsTree, node int, method string) bool {
	call_arguments := t.list(node, .arguments) or { []int{} }
	return match method {
		'stroke' {
			call_arguments.len == 0
		}
		'fill', 'clip' {
			call_arguments.len == 0
				|| (call_arguments.len == 1 && unevp2d_is_fill_rule(t, call_arguments[0]))
		}
		'isPointInStroke' {
			call_arguments.len == 2
		}
		else {
			call_arguments.len == 2
				|| (call_arguments.len == 3 && unevp2d_is_fill_rule(t, call_arguments[2]))
		}
	}
}

// unevp2d_path_call ports getPathCall.
fn (mut c Checker) unevp2d_path_call(t &estree.EsTree, node int, region int, mut ctx Unevp2dContext) ?Unevp2dPathCall {
	method := unevp2d_method(t, node)
	is_builder := method in unevp2d_builders
	is_consumer := method in unevp2d_consumers && unevp2d_uses_current_path(t, node, method)
	is_boundary := method == 'beginPath'
	if !is_builder && !is_consumer && !is_boundary {
		return none
	}
	receiver := t.node(t.node(node, .callee)?, .object)?
	mut visited := map[int]bool{}
	if c.unevp2d_context_kind(t, receiver, mut ctx, mut visited) != .target {
		return none
	}
	return Unevp2dPathCall{
		node:        node
		receiver:    receiver
		variable:    c.unb_find_variable(ctx.root, t, unevp2d_root_identifier(t, receiver))
		is_builder:  is_builder
		is_consumer: is_consumer
		is_boundary: is_boundary
		region:      region
	}
}

// unevp2d_root_identifier ports getRootIdentifier: -1 for none.
fn unevp2d_root_identifier(t &estree.EsTree, from int) int {
	mut node := from
	for {
		match t.typ(node) {
			.identifier {
				return node
			}
			.member_expression {
				node = t.node(node, .object) or { return -1 }
			}
			.ts_as_expression, .ts_satisfies_expression, .ts_type_assertion,
			.ts_non_null_expression,
			.chain_expression {
				node = t.node(node, .expression) or { return -1 }
			}
			else {
				return -1
			}
		}
	}
	return -1
}

// ---- the type of the receiver

// unevp2d_combine_union and unevp2d_combine_intersection port combineUnionTypes and
// combineIntersectionTypes.
fn unevp2d_combine_union(kinds []UnbKind) UnbKind {
	non_nullish := kinds.filter(it != .nullish)
	if non_nullish.len > 0 && non_nullish.all(it == .target) {
		return .target
	}
	return if !kinds.any(it == .unknown) && kinds.any(it == .non_target) {
		UnbKind.non_target
	} else {
		UnbKind.unknown
	}
}

fn unevp2d_combine_intersection(kinds []UnbKind) UnbKind {
	if kinds.any(it == .target) {
		return .target
	}
	return if kinds.all(it == .non_target) { UnbKind.non_target } else { UnbKind.unknown }
}

// unevp2d_reference_kind ports getTypeReferenceType, for the name of the type (-1 or a qualified name
// is no canvas context).
fn (mut c Checker) unevp2d_reference_kind(t &estree.EsTree, type_name int, scope int, ctx &Unevp2dContext, mut visited map[int]bool) UnbKind {
	if type_name < 0 || t.typ(type_name) != .identifier {
		return .non_target
	}
	name := t.string_of(type_name, .name) or { return .non_target }
	tree := c.scope_tree(ctx.root)
	variable := tree.find_variable(scope, name, -1)
	if variable < 0 || tree.variables[variable].defs.len == 0 {
		return if name in unevp2d_context_types { UnbKind.target } else { UnbKind.non_target }
	}
	if visited[variable] {
		return .unknown
	}
	def := tree.variables[variable].defs[0]
	if def.kind != .type_definition {
		return .non_target
	}
	definition := c.es_index_of(t, def.node) or { return .non_target }
	definition_scope := tree.variables[variable].scope
	visited[variable] = true
	mut kind := UnbKind.non_target
	match t.typ(definition) {
		.ts_type_alias_declaration {
			annotation := c.un_alias_annotation(t, definition)
			if annotation >= 0 {
				kind = c.unevp2d_annotation_kind(t, annotation, definition_scope, ctx, mut visited)
			}
		}
		.ts_interface_declaration {
			for heritage in t.list(definition, .extends_) or { []int{} } {
				if c.unevp2d_reference_kind(t, t.node(heritage, .expression) or { -1 }, definition_scope,
					ctx, mut visited) == .target {
					kind = .target
					break
				}
			}
		}
		.ts_type_parameter {
			if constraint := t.node(definition, .constraint) {
				kind = c.unevp2d_annotation_kind(t, constraint, definition_scope, ctx, mut visited)
			}
		}
		else {}
	}
	visited.delete(variable)
	return kind
}

// unevp2d_annotation_kind ports getTypeAnnotationType (-1 for no annotation).
fn (mut c Checker) unevp2d_annotation_kind(t &estree.EsTree, node int, scope int, ctx &Unevp2dContext, mut visited map[int]bool) UnbKind {
	if node < 0 {
		return .unknown
	}
	match t.typ(node) {
		.ts_type_annotation {
			return c.unevp2d_annotation_kind(t, t.node(node, .type_annotation) or { -1 }, scope, ctx, mut
				visited)
		}
		.ts_type_operator {
			return if (t.string_of(node, .operator) or { '' }) == 'readonly' {
				c.unevp2d_annotation_kind(t, t.node(node, .type_annotation) or { -1 }, scope, ctx, mut
					visited)
			} else {
				UnbKind.unknown
			}
		}
		.ts_type_reference {
			return c.unevp2d_reference_kind(t, t.node(node, .type_name) or { -1 }, scope, ctx, mut
				visited)
		}
		.ts_union_type, .ts_intersection_type {
			mut kinds := []UnbKind{}
			for part in t.list(node, .types) or { []int{} } {
				kinds << c.unevp2d_annotation_kind(t, part, scope, ctx, mut visited)
			}
			return if t.typ(node) == .ts_union_type {
				unevp2d_combine_union(kinds)
			} else {
				unevp2d_combine_intersection(kinds)
			}
		}
		.ts_null_keyword, .ts_undefined_keyword {
			return .nullish
		}
		else {
			return if t.typ(node) in unevp2d_non_canvas_annotations {
				UnbKind.non_target
			} else {
				UnbKind.unknown
			}
		}
	}
}

// unevp2d_ts_kind ports getTypeScriptType; `path` are the types it comes from.
fn (mut c Checker) unevp2d_ts_kind(from TypeResponse, path []int) !UnbKind {
	typ := c.unc_non_nullable_type(from)!
	if unc_is_unknown_type(typ) || typ.id in path || path.len > 50 {
		return .unknown
	}
	mut types := path.clone()
	types << typ.id
	if typ.flags & type_flag_type_parameter != 0 {
		constraint := c.base_constraint(typ)!
		return if constraint.is_null() {
			UnbKind.unknown
		} else {
			c.unevp2d_ts_kind(constraint, types)!
		}
	}
	if typ.flags & (type_flag_union | type_flag_intersection) != 0 {
		mut kinds := []UnbKind{}
		for part in c.members_of(typ)! {
			kinds << c.unevp2d_ts_kind(part, types)!
		}
		return if typ.flags & type_flag_union != 0 {
			unevp2d_combine_union(kinds)
		} else {
			unevp2d_combine_intersection(kinds)
		}
	}
	symbol := c.unb_type_symbol(typ)!
	if symbol.name in unevp2d_context_types && c.unc_is_default_library_symbol(symbol)! {
		return .target
	}
	for base in c.unb_ts_base_types(typ)! {
		if c.unevp2d_ts_kind(base, types)! == .target {
			return .target
		}
	}
	return .non_target
}

// unevp2d_context_kind ports getCanvasContextType.
fn (mut c Checker) unevp2d_context_kind(t &estree.EsTree, node int, mut ctx Unevp2dContext, mut visited map[int]bool) UnbKind {
	if typ := c.unb_type_of(t, node, ctx.abs_path, mut ctx.stats) {
		kind := c.unevp2d_ts_kind(typ, []) or { UnbKind.unknown }
		if kind != .unknown {
			return kind
		}
	}
	kind := c.unevp2d_syntax_kind(t, node, mut ctx, mut visited)
	if kind != .unknown {
		return kind
	}
	// isGet2DContextCall and isGetNon2DContextCall
	if unevp2d_method(t, node) == 'getContext' {
		call_arguments := t.list(node, .arguments) or { []int{} }
		if call_arguments.len > 0 {
			value := un_static_string_value(t, call_arguments[0]) or { '' }
			return if value == '2d' { UnbKind.target } else { UnbKind.non_target }
		}
	}
	return .unknown
}

// unevp2d_syntax_kind ports getCanvasContextTypeFromSyntax.
fn (mut c Checker) unevp2d_syntax_kind(t &estree.EsTree, node int, mut ctx Unevp2dContext, mut visited map[int]bool) UnbKind {
	match t.typ(node) {
		.identifier {
			kind := c.unevp2d_variable_kind(t, node, mut ctx, mut visited)
			if kind != .unknown {
				return kind
			}
			return if (t.string_of(node, .name) or { '' }) in ['context', 'ctx'] {
				UnbKind.target
			} else {
				UnbKind.unknown
			}
		}
		.ts_satisfies_expression, .ts_as_expression, .ts_type_assertion {
			mut type_variables := map[int]bool{}
			kind := c.unevp2d_annotation_kind(t, t.node(node, .type_annotation) or { -1 }, c.unb_scope_of(ctx.root,
				t, node), ctx, mut type_variables)
			return if kind == .unknown {
				c.unevp2d_context_kind(t, t.node(node, .expression) or { return .unknown }, mut ctx, mut
					visited)
			} else {
				kind
			}
		}
		.ts_non_null_expression, .chain_expression {
			return c.unevp2d_context_kind(t, t.node(node, .expression) or { return .unknown }, mut
				ctx, mut visited)
		}
		.object_expression, .array_expression, .function_expression, .arrow_function_expression,
		.class_expression, .new_expression {
			return .non_target
		}
		else {
			return .unknown
		}
	}
}

// unevp2d_variable_kind ports getTypeFromVariable.
fn (mut c Checker) unevp2d_variable_kind(t &estree.EsTree, node int, mut ctx Unevp2dContext, mut visited map[int]bool) UnbKind {
	variable := c.unb_find_variable(ctx.root, t, node)
	def := c.unb_single_definition(ctx.root, variable) or { return .unknown }
	if visited[variable] {
		return .unknown
	}
	name := c.unevents_definition_name(t, def)
	if name >= 0 {
		if annotation := t.node(name, .type_annotation) {
			mut type_variables := map[int]bool{}
			kind := c.unevp2d_annotation_kind(t, annotation, c.unb_scope_of(ctx.root, t, name), ctx, mut
				type_variables)
			return if kind == .unknown { UnbKind.non_target } else { kind }
		}
	}
	if def.kind != .variable {
		return .unknown
	}
	if def.parent_kind != 'const'
		&& unb_has_write_after_initialization(c.scope_tree(ctx.root), variable) {
		return .non_target
	}
	init := c.es_index_of(t, def.init or { return .unknown }) or { return .unknown }
	visited[variable] = true
	kind := c.unevp2d_context_kind(t, init, mut ctx, mut visited)
	visited.delete(variable)
	return kind
}

// ---- repeated functions

// unevp2d_function_variables ports getFunctionVariables: the names a function is called by.
fn (mut c Checker) unevp2d_function_variables(t &estree.EsTree, node int, ctx &Unevp2dContext) []int {
	mut variables := []int{}
	if t.typ(node) == .function_declaration {
		if id := t.node(node, .id) {
			variable := c.unb_find_variable(ctx.root, t, id)
			if variable >= 0
				&& !unb_has_write_after_initialization(c.scope_tree(ctx.root), variable) {
				variables << variable
			}
		}
	}
	parent := t.nodes[node].parent
	if un_is_type(t, parent, .variable_declarator)
		&& c.unevents_is_const_declaration(t, t.nodes[parent].parent)
		&& t.node(parent, .init) or { -1 } == node {
		variable := c.unb_find_variable(ctx.root, t, t.node(parent, .id) or { -1 })
		if variable >= 0 {
			variables << variable
		}
	}
	return variables
}

// unevp2d_is_repeated_scheduler ports isRepeatedSchedulerCall.
fn (mut c Checker) unevp2d_is_repeated_scheduler(t &estree.EsTree, node int, ctx &Unevp2dContext) bool {
	callee := t.node(node, .callee) or { return false }
	if t.typ(callee) == .identifier {
		return (t.string_of(callee, .name) or { '' }) in unevp2d_repeated_callbacks
			&& c.unb_is_global_identifier(ctx.root, t, callee)
	}
	return un_is_member(t, callee,
		objects:    unevp2d_global_objects
		properties: unevp2d_repeated_callbacks
		optional:   false
		computed:   false
	) && c.unb_is_global_identifier(ctx.root, t, t.node(callee, .object) or { -1 })
}

// unevp2d_is_repeated_callback ports isRepeatedCallbackFunction.
fn (mut c Checker) unevp2d_is_repeated_callback(t &estree.EsTree, node int, ctx &Unevp2dContext) bool {
	parent := t.nodes[node].parent
	if !un_is_type(t, parent, .call_expression) {
		return false
	}
	call_arguments := t.list(parent, .arguments) or { []int{} }
	return call_arguments.len > 0 && call_arguments[0] == node
		&& c.unevp2d_is_repeated_scheduler(t, parent, ctx)
}

// unevp2d_repeated_infos ports getRepeatedInfos: which ones run more than once.
fn unevp2d_repeated_infos(infos []Unevp2dInfo) []bool {
	mut variable_to_info := map[int]int{}
	for i, info in infos {
		for variable in info.variables {
			variable_to_info[variable] = i
		}
	}
	mut repeated_infos := []bool{len: infos.len}
	mut queue := []int{}
	for i, info in infos {
		if info.repeated && !repeated_infos[i] {
			repeated_infos[i] = true
			queue << i
		}
	}
	for info in infos {
		for call in info.calls {
			called := variable_to_info[call.variable] or { continue }
			if call.repeated && !repeated_infos[called] {
				repeated_infos[called] = true
				queue << called
			}
		}
	}
	for i := 0; i < queue.len; i++ {
		for call in infos[queue[i]].calls {
			called := variable_to_info[call.variable] or { continue }
			if !repeated_infos[called] {
				repeated_infos[called] = true
				queue << called
			}
		}
	}
	return repeated_infos
}

// unevp2d_groups ports getGroups.
fn (mut c Checker) unevp2d_groups(t &estree.EsTree, calls []Unevp2dPathCall) []Unevp2dGroup {
	mut groups := []Unevp2dGroup{}
	for call in calls {
		mut at := -1
		for i := groups.len - 1; i >= 0; i-- {
			if !groups[i].closed && groups[i].variable == call.variable
				&& groups[i].region == call.region
				&& c.un_is_same_reference(t, groups[i].receiver, call.receiver) {
				at = i
				break
			}
		}
		if call.is_boundary {
			if at >= 0 {
				groups[at].closed = true
			}
			continue
		}
		if at < 0 {
			at = groups.len
			groups << Unevp2dGroup{
				receiver: call.receiver
				variable: call.variable
				region:   call.region
			}
		}
		if call.is_builder {
			groups[at].builders << call
		}
		if call.is_consumer {
			groups[at].consumers << call
		}
	}
	return groups
}
