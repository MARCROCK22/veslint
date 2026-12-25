module rules

import estree

// Helpers of eslint-plugin-unicorn 81.0.2 that only the rules of events and timers use:
// shared/late-event-handler.js, shared/abort-controller.js, shared/dom-events.js, utils/is-event.js and
// getStaticPropertyName of utils/member-expression.js.

// ---- names

// unevents_property_name ports getPropertyName(node) of eslint-utils (without a scope) for a member
// expression, a property or a class member; none when it is not static.
fn (mut c Checker) unevents_property_name(t &estree.EsTree, node int) ?string {
	if t.typ(node) != .member_expression {
		return c.un_property_name(t, node)
	}
	property := t.node(node, .property)?
	if t.flag(node, .computed) or { false } {
		return c.un_string_if_constant(t, property)
	}
	if t.typ(property) == .private_identifier {
		return none
	}
	return t.string_of(property, .name)
}

// unevents_static_property_name ports getStaticPropertyName: getPropertyName, none too for a computed
// name with side effects.
fn (mut c Checker) unevents_static_property_name(t &estree.EsTree, node int) ?string {
	if t.flag(node, .computed) or { false } {
		key := if t.typ(node) == .member_expression { estree.Key.property } else { estree.Key.key }
		if unb_has_possible_side_effect(t, t.node(node, key)?) {
			return none
		}
	}
	return c.unevents_property_name(t, node)
}

// ---- event handlers

// UneventsSuspension ports trackEventHandlerSuspension: the functions that have passed a suspension
// point at the current place of the traversal. The rule gives it every node it leaves.
struct UneventsSuspension {
mut:
	suspended map[int]bool
}

fn (mut s UneventsSuspension) leave(t &estree.EsTree, node int) {
	if t.typ(node) !in [.await_expression, .yield_expression, .for_of_statement, .for_statement,
		.block_statement] || !unc_is_suspension_point(t, node) {
		return
	}
	function := unc_enclosing_function(t, node)
	if function >= 0 {
		s.suspended[function] = true
	}
}

// has_suspended tells whether the function can have suspended when it gets to the node.
fn (s &UneventsSuspension) has_suspended(t &estree.EsTree, node int, function int) bool {
	if function in s.suspended {
		return true
	}
	mut child := node
	mut current := t.nodes[node].parent
	for current >= 0 && current != function {
		// Classic `for` header resources are disposed on loop exit. Only child suspension points can
		// affect a later iteration.
		if unc_is_repeated_loop_part(t, current, child) && (unc_is_suspending_iteration(t, current)
			|| t.children(current).any(unc_contains_suspension_point(t, it))) {
			return true
		}
		child = current
		current = t.nodes[current].parent
	}
	return false
}

// unevents_is_event_name ports eventParameterNamePattern,
// `/^(?:e|event|evt|[a-z][\dA-Za-z]*Event)$/u`.
fn unevents_is_event_name(name string) bool {
	if name in ['e', 'event', 'evt'] {
		return true
	}
	return name.len > 5 && name.ends_with('Event') && name[0] >= `a` && name[0] <= `z`
		&& name.bytes().all(it.is_alnum())
}

// unevents_parameter_definition is `variable?.defs.find(({type}) => type === 'Parameter')` of the
// variable of an identifier.
fn (mut c Checker) unevents_parameter_definition(root C.vt_node, t &estree.EsTree, identifier int) ?ScopeDefinition {
	v := c.unb_find_variable(root, t, identifier)
	if v < 0 {
		return none
	}
	for def in c.scope_tree(root).variables[v].defs {
		if def.kind == .parameter {
			return def
		}
	}
	return none
}

// unevents_definition_name is the `name` of a definition: its Identifier, the one a pattern binds
// for a shorthand property (`{a}`, `{a = 1}`); -1 for none.
fn (mut c Checker) unevents_definition_name(t &estree.EsTree, def ScopeDefinition) int {
	node := c.un_reference_node(t, def.name) or { return -1 }
	return if t.typ(node) == .assignment_pattern { t.node(node, .left) or { -1 } } else { node }
}

// unevents_function_of is the `node` of the definition of a parameter when it is a function
// (isFunction), else -1.
fn (mut c Checker) unevents_function_of(t &estree.EsTree, def ScopeDefinition) int {
	mut node := c.es_index_of(t, def.node) or { return -1 }
	// A method is a function whose tree-sitter node is the one of its definition too.
	if t.typ(node) in [.method_definition, .property] {
		node = t.node(node, .value) or { return -1 }
	}
	// The arrow functions around an `{#each}` or a `{#snippet}` of a .svelte file are veslint's.
	if !unb_is_function(t, node) || c.svelte_wrapper_es_statement(t, node) {
		return -1
	}
	return node
}

const unevents_react_event_types = ['AnimationEvent', 'BaseSyntheticEvent', 'ChangeEvent',
	'ClipboardEvent', 'CompositionEvent', 'DragEvent', 'FocusEvent', 'FormEvent', 'InputEvent',
	'InvalidEvent', 'KeyboardEvent', 'MouseEvent', 'PointerEvent', 'SubmitEvent', 'SyntheticEvent',
	'TouchEvent', 'ToggleEvent', 'TransitionEvent', 'UIEvent', 'WheelEvent']

const unevents_event_types = ['AnimationEvent', 'AnimationPlaybackEvent', 'AudioProcessingEvent',
	'BeforeUnloadEvent', 'BlobEvent', 'ClipboardEvent', 'CloseEvent', 'CommandEvent', 'CompositionEvent',
	'ContentVisibilityAutoStateChangeEvent', 'CookieChangeEvent', 'CustomEvent', 'DeviceMotionEvent',
	'DeviceOrientationEvent', 'DragEvent', 'ErrorEvent', 'Event', 'ExtendableCookieChangeEvent',
	'ExtendableEvent', 'ExtendableMessageEvent', 'FetchEvent', 'FocusEvent', 'FontFaceSetLoadEvent',
	'FormDataEvent', 'GPUUncapturedErrorEvent', 'GamepadEvent', 'HashChangeEvent',
	'IDBVersionChangeEvent', 'InputEvent', 'KeyboardEvent', 'MIDIConnectionEvent', 'MIDIMessageEvent',
	'MediaEncryptedEvent', 'MediaKeyMessageEvent', 'MediaQueryListEvent', 'MediaStreamTrackEvent',
	'MessageEvent', 'MouseEvent', 'NavigateEvent', 'NavigationCurrentEntryChangeEvent',
	'NotificationEvent', 'OfflineAudioCompletionEvent', 'PageRevealEvent', 'PageSwapEvent',
	'PageTransitionEvent', 'PaymentMethodChangeEvent', 'PaymentRequestUpdateEvent',
	'PictureInPictureEvent', 'PointerEvent', 'PopStateEvent', 'ProgressEvent', 'PromiseRejectionEvent',
	'PushEvent', 'PushSubscriptionChangeEvent', 'RTCDataChannelEvent', 'RTCDTMFToneChangeEvent',
	'RTCErrorEvent', 'RTCPeerConnectionIceErrorEvent', 'RTCPeerConnectionIceEvent', 'RTCTrackEvent',
	'RTCTransformEvent', 'SecurityPolicyViolationEvent', 'SpeechRecognitionErrorEvent',
	'SpeechRecognitionEvent', 'SpeechSynthesisErrorEvent', 'SpeechSynthesisEvent', 'StorageEvent',
	'SubmitEvent', 'TaskPriorityChangeEvent', 'TextEvent', 'ToggleEvent', 'TouchEvent', 'TrackEvent',
	'TransitionEvent', 'UIEvent', 'WebGLContextEvent', 'WheelEvent', 'BaseSyntheticEvent', 'ChangeEvent',
	'FormEvent', 'InvalidEvent', 'SyntheticEvent']

// unevents_event_options are the options of isEvent (unb_is_target) and isKnownNonEvent
// (unb_is_known_non_target).
fn unevents_event_options() UnbTypeOptions {
	return UnbTypeOptions{
		family:                            .builtin
		prefer_type_reference_definitions: true
		target_type_names:                 unevents_event_types
		target_type_imports:               {
			'react': unevents_react_event_types
		}
		target_type_namespace_imports:     {
			'react': unevents_react_event_types
		}
	}
}

// ---- shared/abort-controller.js

// unevents_next_statement ports getNextStatement: the statement after `statement` in the same
// statement list, -1 for none (or for a statement that is not in a list, like `export const x = …`).
fn unevents_next_statement(t &estree.EsTree, statement int) int {
	parent := t.nodes[statement].parent
	if parent < 0 {
		return -1
	}
	statements := t.list(parent, .body) or { t.list(parent, .consequent) or { return -1 } }
	return if statement in statements { unb_sibling(t, statement, 1) } else { -1 }
}

// unevents_is_const_declaration tells a `const` declaration. The declarator of a `{@const}` of a
// .svelte file is in a SvelteConstTag, which has no `kind`.
fn (c &Checker) unevents_is_const_declaration(t &estree.EsTree, declaration int) bool {
	if !un_is_type(t, declaration, .variable_declaration)
		|| (t.string_of(declaration, .kind) or { '' }) != 'const' {
		return false
	}
	if !c.is_svelte() {
		return true
	}
	declarators := t.list(declaration, .declarations) or { return true }
	return declarators.len == 0
		|| t.nodes[declarators[0]].start !in c.svelte.doc.lint_const_tags
}

// unevents_merge_fixes is merge_fixes for a suggestion whose pieces can be in the script and in the
// template of a .svelte file; its finding has `fix_in_file: c.is_svelte()`.
fn (c &Checker) unevents_merge_fixes(fixes []Fix) !(bool, Fix) {
	if c.is_svelte() {
		return c.svelte_merge_fixes(fixes)
	}
	return c.merge_fixes(fixes)
}

// unevents_is_abort_controller_declarator ports isAbortControllerDeclarator: `const controller = new
// AbortController()`, alone in its declaration and where the global `AbortSignal` is available.
fn (mut c Checker) unevents_is_abort_controller_declarator(root C.vt_node, t &estree.EsTree, declarator int) bool {
	declaration := t.nodes[declarator].parent
	id := t.node(declarator, .id) or { return false }
	init := t.node(declarator, .init) or { return false }
	return c.unevents_is_const_declaration(t, declaration)
		&& (t.list(declaration, .declarations) or { []int{} }).len == 1
		&& t.typ(id) == .identifier && un_is_new(t, init,
		names:            ['AbortController']
		arguments_length: 0
	) && c.unb_is_global_identifier(root, t, t.node(init, .callee) or { -1 })
		&& c.unc_is_global_name_available(root, t, 'AbortSignal', id)
}

// unevents_callback_expression ports getCallbackExpression, -1 for none.
fn unevents_callback_expression(t &estree.EsTree, callback int) int {
	if callback < 0 || t.typ(callback) !in [.arrow_function_expression, .function_expression]
		|| (t.flag(callback, .async) or { false }) || (t.flag(callback, .generator) or { false })
		|| (t.list(callback, .params) or { []int{} }).len > 0 {
		return -1
	}
	return un_function_only_expression(t, callback)
}

// unevents_is_source_reason ports isSourceReason: `signal.reason` of the source signal.
fn (mut c Checker) unevents_is_source_reason(root C.vt_node, t &estree.EsTree, node int, source_signal int) bool {
	if !un_is_member(t, node, properties: ['reason'], computed: false, optional: false) {
		return false
	}
	object := un_unwrap_ts_expression(t, t.node(node, .object) or { return false })
	source := un_unwrap_ts_expression(t, source_signal)
	return un_is_type(t, object, .identifier) && un_is_type(t, source, .identifier)
		&& c.unc_is_same_binding(root, t, object, source)
}

// unevents_abort_reference ports getAbortReference: the `controller` identifier of a callback that
// only calls `controller.abort()` (or `controller.abort(source.reason)` when `source_signal` is
// given, -1 without it), -1 for another callback.
fn (mut c Checker) unevents_abort_reference(root C.vt_node, t &estree.EsTree, callback int, controller_name string, source_signal int) int {
	expression := unevents_callback_expression(t, callback)
	if !un_is_call(t, expression, optional: false) {
		return -1
	}
	callee := t.node(expression, .callee) or { return -1 }
	if !un_is_member(t, callee, properties: ['abort'], computed: false, optional: false) {
		return -1
	}
	object := t.node(callee, .object) or { return -1 }
	if t.typ(object) != .identifier || (t.string_of(object, .name) or { '' }) != controller_name {
		return -1
	}
	arguments := t.list(expression, .arguments) or { []int{} }
	if arguments.len == 0 || (source_signal >= 0 && arguments.len == 1
		&& c.unevents_is_source_reason(root, t, arguments[0], source_signal)) {
		return object
	}
	return -1
}

// unevents_is_signal_alias_or_write ports isSignalAliasOrWrite: an alias like `const signal =
// controller.signal`, or a write through a TypeScript wrapper.
fn unevents_is_signal_alias_or_write(t &estree.EsTree, node int) bool {
	parent := t.nodes[un_outermost_ts_expression(t, node)].parent
	return un_is_type(t, parent, .variable_declarator) || un_is_type(t, parent, .assignment_expression)
}

// unevents_is_reason_sensitive_read ports isReasonSensitiveRead: `signal.reason` or
// `signal.throwIfAborted`.
fn (mut c Checker) unevents_is_reason_sensitive_read(t &estree.EsTree, node int) bool {
	expression := un_outermost_ts_expression(t, node)
	parent := t.nodes[expression].parent
	return un_is_type(t, parent, .member_expression) && t.node(parent, .object) or { -1 } == expression
		&& (c.un_property_name_in(t, parent) or { '' }) in ['reason', 'throwIfAborted']
}

// unevents_signal_member ports getSignalMember: the `controller.signal` of the identifier, -1 when it
// cannot be replaced.
fn (mut c Checker) unevents_signal_member(t &estree.EsTree, identifier int) int {
	parent := t.nodes[identifier].parent
	if !un_is_member(t, parent, properties: ['signal'], computed: false, optional: false)
		|| t.node(parent, .object) or { -1 } != identifier || un_is_left_hand_side(t, parent)
		|| c.unevents_is_reason_sensitive_read(t, parent)
		|| unevents_is_signal_alias_or_write(t, parent) {
		return -1
	}
	return parent
}

// unevents_signal_members ports getSignalMembers: the `controller.signal` reads to replace; none when
// an abort reference is not the declared controller, when there are no reads, or when the
// controller is used in any other way.
fn (mut c Checker) unevents_signal_members(root C.vt_node, t &estree.EsTree, declarator int, abort_references []int) ?[]int {
	variable := c.unb_find_variable(root, t, t.node(declarator, .id)?)
	if variable < 0 {
		return none
	}
	for reference in abort_references {
		if c.unb_find_variable(root, t, reference) != variable {
			return none
		}
	}
	tree := c.scope_tree(root)
	mut members := []int{}
	for r in tree.variables[variable].references {
		reference := tree.references[r]
		identifier := c.un_reference_node(t, reference.identifier)?
		if identifier in abort_references || reference.init {
			continue
		}
		if reference.write {
			return none
		}
		member := c.unevents_signal_member(t, identifier)
		if member < 0 {
			return none
		}
		members << member
	}
	return if members.len > 0 { members } else { none }
}

// unevents_has_name_conflict ports hasNameConflict: another variable has the name where the node is.
fn (mut c Checker) unevents_has_name_conflict(root C.vt_node, t &estree.EsTree, name string, variable int, node int) bool {
	existing := c.scope_tree(root).find_variable(c.unb_scope_of(root, t, node), name, -1)
	return existing >= 0 && existing != variable
}

// unevents_replacement_name ports getReplacementName: `signal` for `controller` and `abortSignal` for
// `abortController`, when the names are free.
fn (mut c Checker) unevents_replacement_name(root C.vt_node, t &estree.EsTree, name string, id int, signal_members []int) string {
	replacement := match name {
		'abortController' { 'abortSignal' }
		'controller' { 'signal' }
		else { return name }
	}
	variable := c.unb_find_variable(root, t, id)
	if c.unevents_has_name_conflict(root, t, replacement, variable, id)
		|| signal_members.any(c.unevents_has_name_conflict(root, t, replacement, variable, it)) {
		return name
	}
	return replacement
}

// UneventsAbortProblem are the options of getAbortControllerProblem.
struct UneventsAbortProblem {
	declarator     int
	statements     []int // the statements after the declaration to remove
	replacement    string
	signal_members []int
	message_id     string
	suggestion_id  string
}

// unevents_abort_controller_problem ports getAbortControllerProblem.
fn (mut c Checker) unevents_abort_controller_problem(root C.vt_node, t &estree.EsTree, tokens &SourceTokens, o UneventsAbortProblem) ?Finding {
	id := t.node(o.declarator, .id)?
	init := t.node(o.declarator, .init)?
	declaration := t.nodes[o.declarator].parent
	last_statement := o.statements.last()
	problem := Finding{
		stmt:       c.es_tree_position(t, id)
		message_id: o.message_id
	}
	// Withhold suggestions for comments inside or between removed statements, and for comments trailing
	// the last removed statement.
	mut affected := [UnbRange{t.nodes[declaration].end, t.nodes[last_statement].end},
		unb_node_range(t, init)]
	annotation := t.node(id, .type_annotation) or { -1 }
	if annotation >= 0 {
		affected << unb_node_range(t, annotation)
	}
	affected << o.signal_members.map(unb_node_range(t, it))
	if c.unb_last_trailing_comment_on_same_line(t, tokens, last_statement, false) != none {
		return problem
	}
	if affected.any(c.unb_would_remove_comments(tokens, it, [], false)) {
		return problem
	}
	name := t.string_of(id, .name)?
	replacement_name := c.unevents_replacement_name(root, t, name, id, o.signal_members)
	mut fixes := [fix_replace_range(t.nodes[init].start, t.nodes[init].end, o.replacement)]
	if annotation >= 0 {
		fixes << fix_replace_range(t.nodes[annotation].start, t.nodes[annotation].end, ': AbortSignal')
	}
	if replacement_name != name {
		// The identifier can have a type annotation in its range.
		fixes << fix_replace_range(t.nodes[id].start, t.nodes[id].start + name.len, replacement_name)
	}
	for member in o.signal_members {
		fixes << fix_replace_range(t.nodes[member].start, t.nodes[member].end, replacement_name)
	}
	fixes << c.unc_remove_statement(t, tokens, o.statements[0], last_statement, false)
	has_fix, fix := c.unevents_merge_fixes(fixes) or { return problem }
	if !has_fix {
		return problem
	}
	return Finding{
		...problem
		fix_in_file: c.is_svelte()
		suggestions: [Suggestion{
			message_id: o.suggestion_id
			fix:        fix
		}]
	}
}
