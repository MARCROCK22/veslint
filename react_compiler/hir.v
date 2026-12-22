module react_compiler

// Port of HIR.ts: the data types of the two forms a function goes through (the control-flow graph, HIR,
// and the tree of reactive scopes, ReactiveFunction). README.md explains the representation; in short:
//
// - Upstream's objects with an identity (Identifier, Place, Type, ReactiveScope, Instruction,
//   BasicBlock, Terminal, Phi…) are @[heap] structs passed as `&T`, and a pass mutates them in place.
// - Upstream's unions by `kind` (InstructionValue, Terminal, AliasingEffect, Type…) are ONE struct with
//   a `kind` enum and the fields of every variant. `match v.kind {` is the `switch (v.kind)`.
// - `null` is `nil` for a reference (`isnil(x)`) and -1 for an id (no_id).
// - Map and Set are V maps (`map[int]T`, `map[int]bool`), which keep the insertion order as JavaScript
//   does; a small Set whose order matters (preds, phis) is an array.

// no_id is the `null` of an id: BlockId, ScopeId, IdentifierId…
pub const no_id = -1

// SourceLocation is a Babel `loc`: 1-based lines, 0-based UTF-16 columns, and the byte offsets of the
// source. The zero value is GeneratedSource, and also `null`: neither is printed nor reported.
pub struct SourceLocation {
pub:
	start_line   int
	start_column int
	end_line     int
	end_column   int
	start        int
	end          int
}

pub const generated_source = SourceLocation{}

@[inline]
pub fn (l SourceLocation) is_generated() bool {
	return l.start_line == 0
}

// ---------------------------------------------------------------------------- ReactiveFunction

@[heap]
pub struct ReactiveFunction {
pub mut:
	loc        SourceLocation
	id         string // '' when the function has no name
	name_hint  string
	params     []PlaceItem // .place or .spread
	generator  bool
	async      bool
	body       []&ReactiveStatement
	env        &Environment
	directives []string
}

pub type ReactiveBlock = []&ReactiveStatement

pub enum ReactiveStatementKind {
	instruction
	terminal
	scope
	pruned_scope
}

// ReactiveStatement: .instruction has `instruction`; .terminal has `terminal` and `label`; .scope and
// .pruned_scope have `scope` and `instructions`.
@[heap]
pub struct ReactiveStatement {
pub mut:
	kind         ReactiveStatementKind
	instruction  &Instruction      = unsafe { nil }
	terminal     &ReactiveTerminal = unsafe { nil }
	has_label    bool
	label        ReactiveLabel
	scope        &ReactiveScope = unsafe { nil }
	instructions []&ReactiveStatement
}

pub struct ReactiveLabel {
pub mut:
	id       int
	implicit bool
}

pub enum ReactiveTerminalKind {
	break_
	continue_
	return_
	throw_
	switch_
	do_while
	while_
	for_
	for_of
	for_in
	if_
	label
	try_
}

pub enum ReactiveTerminalTargetKind {
	implicit
	labeled
	unlabeled
}

// ReactiveTerminal has the fields of every kind of reactive terminal. The fields that hold a block are
// `[]&ReactiveStatement`; where the block itself can be null upstream there is a `has_…` flag.
@[heap]
pub struct ReactiveTerminal {
pub mut:
	kind        ReactiveTerminalKind
	id          int
	loc         SourceLocation
	target      int                        // break, continue: a BlockId
	target_kind ReactiveTerminalTargetKind // break, continue
	value       &Place = unsafe { nil } // return, throw
	test        &Place = unsafe { nil } // switch, if
	// do-while, while, for, for-of, for-in: values (ReactiveValue)
	init_value      &InstructionValue = unsafe { nil }
	test_value      &InstructionValue = unsafe { nil }
	update_value    &InstructionValue = unsafe { nil } // for; may be nil
	loop            []&ReactiveStatement
	cases           []&ReactiveSwitchCase // switch
	consequent      []&ReactiveStatement  // if
	alternate       []&ReactiveStatement  // if
	has_alternate   bool
	block           []&ReactiveStatement // label, try
	handler_binding &Place = unsafe { nil } // try; may be nil
	handler         []&ReactiveStatement // try
}

@[heap]
pub struct ReactiveSwitchCase {
pub mut:
	test      &Place = unsafe { nil } // nil: the default case
	block     []&ReactiveStatement
	has_block bool
}

// ---------------------------------------------------------------------------- HIRFunction

pub enum ReactFunctionType {
	other
	component
	hook
}

pub fn (t ReactFunctionType) text() string {
	return match t {
		.component { 'Component' }
		.hook { 'Hook' }
		.other { 'Other' }
	}
}

@[heap]
pub struct HIRFunction {
pub mut:
	loc                    SourceLocation
	id                     string // '' when the function has no name
	name_hint              string // '' when there is none
	fn_type                ReactFunctionType
	env                    &Environment
	params                 []PlaceItem // .place or .spread
	return_type_annotation &Node = unsafe { nil }
	returns                &Place
	context                []&Place
	body                   HIR
	generator              bool
	async                  bool
	directives             []string
	aliasing_effects       []&AliasingEffect
	has_aliasing_effects   bool // aliasingEffects is not null
}

// HIR is a control-flow graph: the blocks by id, in reverse postorder.
pub struct HIR {
pub mut:
	entry  int
	blocks map[int]&BasicBlock
}

// block is `blocks.get(id)!`. Use it only where upstream has the `!` too; `id in body.blocks` first
// where it checks.
pub fn (h &HIR) block(id int) &BasicBlock {
	return h.blocks[id] or { unsafe { nil } }
}

pub enum BlockKind {
	block
	value
	loop
	sequence
	catch
}

pub fn (k BlockKind) text() string {
	return k.str()
}

pub fn is_statement_block_kind(kind BlockKind) bool {
	return kind == .block || kind == .catch
}

pub fn is_expression_block_kind(kind BlockKind) bool {
	return !is_statement_block_kind(kind)
}

@[heap]
pub struct BasicBlock {
pub mut:
	kind         BlockKind
	id           int
	instructions []&Instruction
	terminal     &Terminal
	preds        []int  // a Set: add_pred, remove_pred
	phis         []&Phi // a Set of objects
}

pub fn (mut b BasicBlock) add_pred(id int) {
	if id !in b.preds {
		b.preds << id
	}
}

pub fn (mut b BasicBlock) remove_pred(id int) {
	at := b.preds.index(id)
	if at >= 0 {
		b.preds.delete(at)
	}
}

pub enum TerminalKind {
	unsupported
	unreachable
	throw_
	return_
	goto_
	if_
	branch
	switch_
	for_
	for_of
	for_in
	do_while
	while_
	logical
	ternary
	optional
	label
	sequence
	maybe_throw
	try_
	scope
	pruned_scope
}

// text is upstream's `kind`.
pub fn (k TerminalKind) text() string {
	return k.str().trim_right('_').replace('_', '-')
}

pub enum ReturnVariant {
	void
	implicit
	explicit
}

pub fn (v ReturnVariant) text() string {
	return match v {
		.void { 'Void' }
		.implicit { 'Implicit' }
		.explicit { 'Explicit' }
	}
}

pub enum GotoVariant {
	break_
	continue_
	try_
}

// Terminal has the fields of every kind of terminal; the comment of a field names the kinds that use it.
// A block field a kind does not use is no_id.
@[heap]
pub struct Terminal {
pub mut:
	kind            TerminalKind
	id              int
	loc             SourceLocation
	value           &Place = unsafe { nil } // throw, return
	test            &Place = unsafe { nil } // if, branch, switch
	test_block      int    = no_id        // do-while, while, for, for-of, logical, ternary, optional: upstream's `test`
	block           int    = no_id        // goto, label, sequence, try, scope, pruned-scope
	consequent      int    = no_id        // if, branch
	alternate       int    = no_id        // if, branch
	init            int    = no_id        // for, for-of, for-in
	update          int    = no_id        // for; may be no_id
	loop            int    = no_id        // do-while, while, for, for-of, for-in
	fallthrough     int    = no_id        // every kind with a fallthrough (terminal_fallthrough)
	cases           []SwitchCase  // switch
	return_variant  ReturnVariant // return
	goto_variant    GotoVariant   // goto: upstream's `variant`
	operator        string        // logical
	optional        bool          // optional
	handler_binding &Place         = unsafe { nil } // try; may be nil
	handler         int            = no_id        // try; maybe-throw, where it may be no_id
	continuation    int            = no_id        // maybe-throw
	scope           &ReactiveScope = unsafe { nil } // scope, pruned-scope
	effects         []&AliasingEffect // return, maybe-throw
	has_effects     bool              // effects is not null
}

pub struct SwitchCase {
pub mut:
	test  &Place = unsafe { nil } // nil: the default case
	block int
}

// Instruction is an Instruction of the HIR and also a ReactiveInstruction, whose `lvalue` may be nil.
@[heap]
pub struct Instruction {
pub mut:
	id          int
	lvalue      &Place
	value       &InstructionValue
	loc         SourceLocation
	effects     []&AliasingEffect
	has_effects bool // effects is not null
}

// set_effects is `instr.effects = effects`.
pub fn (mut i Instruction) set_effects(effects []&AliasingEffect) {
	i.effects = effects
	i.has_effects = true
}

// clear_effects is `instr.effects = null`.
pub fn (mut i Instruction) clear_effects() {
	i.effects = []
	i.has_effects = false
}

pub fn (mut t Terminal) set_effects(effects []&AliasingEffect) {
	t.effects = effects
	t.has_effects = true
}

pub enum ItemKind {
	place
	spread
	hole
}

// PlaceItem is a `Place | SpreadPattern | Hole`: a parameter, an argument, an element of an array or of
// an array pattern. `place` is nil in a hole.
pub struct PlaceItem {
pub mut:
	kind  ItemKind
	place &Place = unsafe { nil }
}

pub enum PatternKind {
	array
	object
}

// Pattern: .array has `items`, .object has `properties`.
@[heap]
pub struct Pattern {
pub mut:
	kind       PatternKind
	items      []PlaceItem
	properties []ObjectProperty
	loc        SourceLocation
}

pub enum ObjectPropertyKeyKind {
	string_
	identifier
	computed
	number
}

pub struct ObjectPropertyKey {
pub mut:
	kind     ObjectPropertyKeyKind
	name     string // string_, identifier
	computed &Place = unsafe { nil } // computed: upstream's `name`
	number   f64 // number: upstream's `name`
}

// ObjectProperty is an `ObjectProperty | SpreadPattern`; a spread only has `place`.
pub struct ObjectProperty {
pub mut:
	is_spread bool
	key       ObjectPropertyKey
	is_method bool // type: 'method', not 'property'
	place     &Place
}

pub enum InstructionKind {
	const_
	let_
	reassign
	catch
	hoisted_const
	hoisted_let
	hoisted_function
	function
}

pub fn (k InstructionKind) text() string {
	return match k {
		.const_ { 'Const' }
		.let_ { 'Let' }
		.reassign { 'Reassign' }
		.catch { 'Catch' }
		.hoisted_const { 'HoistedConst' }
		.hoisted_let { 'HoistedLet' }
		.hoisted_function { 'HoistedFunction' }
		.function { 'Function' }
	}
}

// convert_hoisted_lvalue_kind gives the kind of the declaration a hoisted kind stands for, or none.
pub fn convert_hoisted_lvalue_kind(kind InstructionKind) ?InstructionKind {
	return match kind {
		.hoisted_let { InstructionKind.let_ }
		.hoisted_const { InstructionKind.const_ }
		.hoisted_function { InstructionKind.function }
		else { none }
	}
}

// LValue is upstream's LValue (`place`) and LValuePattern (`pattern`, in a Destructure).
@[heap]
pub struct LValue {
pub mut:
	place   &Place   = unsafe { nil }
	pattern &Pattern = unsafe { nil }
	kind    InstructionKind
}

@[heap]
pub struct Phi {
pub mut:
	place    &Place
	operands map[int]&Place // by predecessor block
}

pub struct ManualMemoRoot {
pub mut:
	is_global       bool
	value           &Place = unsafe { nil } // NamedLocal
	constant        bool   // NamedLocal
	identifier_name string // Global
}

@[heap]
pub struct ManualMemoDependency {
pub mut:
	root ManualMemoRoot
	path []DependencyPathEntry
	loc  SourceLocation
}

pub enum InstructionValueKind {
	load_local
	load_context
	declare_local
	declare_context
	store_local
	store_context
	destructure
	primitive
	jsx_text
	binary_expression
	new_expression
	call_expression
	method_call
	unary_expression
	type_cast_expression
	jsx_expression
	object_expression
	object_method
	array_expression
	jsx_fragment
	reg_exp_literal
	meta_property
	property_store
	property_load
	property_delete
	computed_store
	computed_load
	computed_delete
	load_global
	store_global
	function_expression
	tagged_template_expression
	template_literal
	await
	get_iterator
	iterator_next
	next_property_of
	prefix_update
	postfix_update
	debugger
	start_memoize
	finish_memoize
	unsupported_node
	// The kinds a ReactiveValue adds.
	logical_expression
	sequence_expression
	conditional_expression
	optional_expression
}

// text is upstream's `kind`.
pub fn (k InstructionValueKind) text() string {
	if k == .jsx_text {
		return 'JSXText'
	}
	return k.str().split('_').map(it.capitalize()).join('')
}

pub enum TypeAnnotationKind {
	cast
	as_
	satisfies
}

// FunctionNodeType is the `type` of a FunctionExpression instruction.
pub enum FunctionNodeType {
	arrow_function_expression
	function_expression
	function_declaration
}

// TemplateQuasi is `{raw, cooked?}`.
pub struct TemplateQuasi {
pub:
	raw        string
	cooked     string
	has_cooked bool
}

// InstructionValue has the fields of every kind of InstructionValue and ReactiveValue. The comment of a
// field names the kinds that use it; the names are upstream's, except where one name has two types
// there.
@[heap]
pub struct InstructionValue {
pub mut:
	kind InstructionValueKind
	loc  SourceLocation
	// place: LoadLocal, LoadContext
	place &Place = unsafe { nil }
	// lvalue: DeclareLocal, DeclareContext, StoreLocal, StoreContext; Destructure (lvalue.pattern)
	lvalue &LValue = unsafe { nil }
	// update_lvalue: PrefixUpdate, PostfixUpdate (upstream's `lvalue`, a Place there)
	update_lvalue &Place = unsafe { nil }
	// value: StoreLocal, StoreContext, StoreGlobal, Destructure, UnaryExpression, TypeCastExpression,
	// PropertyStore, ComputedStore, Await, NextPropertyOf, PrefixUpdate, PostfixUpdate
	value &Place = unsafe { nil }
	// primitive: Primitive (upstream's `value`)
	primitive PrimitiveValue
	// text: JSXText (`value`), StoreGlobal (`name`), RegExpLiteral (`pattern`), MetaProperty (`meta`)
	text string
	// text2: RegExpLiteral (`flags`), MetaProperty (`property`)
	text2 string
	// operator: BinaryExpression, UnaryExpression, LogicalExpression; PrefixUpdate and PostfixUpdate
	// (`operation`)
	operator string
	left     &Place = unsafe { nil } // BinaryExpression
	right    &Place = unsafe { nil } // BinaryExpression
	callee   &Place = unsafe { nil } // CallExpression, NewExpression
	receiver &Place = unsafe { nil } // MethodCall
	// property: MethodCall, ComputedStore, ComputedLoad, ComputedDelete
	property &Place = unsafe { nil }
	args     []PlaceItem // CallExpression, NewExpression, MethodCall: .place or .spread
	// object: PropertyStore, PropertyLoad, PropertyDelete, ComputedStore, ComputedLoad, ComputedDelete
	object &Place = unsafe { nil }
	// property_name: PropertyStore, PropertyLoad, PropertyDelete (upstream's `property`)
	property_name PropertyLiteral
	// TypeCastExpression: `type_` is the lowered type; type_annotation is also the `type` of
	// DeclareLocal and StoreLocal (nil when there is none)
	type_                &Type = unsafe { nil }
	type_annotation      &Node = unsafe { nil }
	type_annotation_kind TypeAnnotationKind
	// JsxExpression: `tag` is nil for a builtin tag, whose name is tag_name
	tag          &Place = unsafe { nil } // also TaggedTemplateExpression
	tag_name     string
	tag_loc      SourceLocation
	props        []JsxAttribute
	children     []&Place // also JsxFragment
	has_children bool     // JsxExpression: children is not null
	opening_loc  SourceLocation
	closing_loc  SourceLocation
	properties   []ObjectProperty // ObjectExpression
	elements     []PlaceItem      // ArrayExpression
	lowered_func &HIRFunction = unsafe { nil } // FunctionExpression, ObjectMethod (`loweredFunc.func`)
	// name, name_hint, function_type: FunctionExpression ('' for null)
	name          string
	name_hint     string
	function_type FunctionNodeType
	binding       &NonLocalBinding = unsafe { nil } // LoadGlobal
	subexprs      []&Place        // TemplateLiteral
	quasis        []TemplateQuasi // TemplateLiteral; TaggedTemplateExpression has one (`value`)
	collection    &Place = unsafe { nil } // GetIterator, IteratorNext
	iterator      &Place = unsafe { nil } // IteratorNext
	// StartMemoize, FinishMemoize
	manual_memo_id   int
	deps             []&ManualMemoDependency
	has_deps         bool // deps is not null
	deps_loc         SourceLocation
	has_invalid_deps bool
	decl             &Place = unsafe { nil }
	pruned           bool
	node             &Node = unsafe { nil } // UnsupportedNode
	// The reactive values: LogicalExpression (left_value, operator, right_value), ConditionalExpression
	// (test_value, consequent_value, alternate_value), SequenceExpression (instructions, id,
	// inner_value), OptionalExpression (id, inner_value, optional).
	left_value       &InstructionValue = unsafe { nil }
	right_value      &InstructionValue = unsafe { nil }
	test_value       &InstructionValue = unsafe { nil }
	consequent_value &InstructionValue = unsafe { nil }
	alternate_value  &InstructionValue = unsafe { nil }
	inner_value      &InstructionValue = unsafe { nil } // upstream's `value`
	instructions     []&Instruction
	id               int
	optional         bool
}

pub type ReactiveValue = InstructionValue

pub enum PrimitiveKind {
	undefined
	null
	boolean
	number
	string_
}

// PrimitiveValue is a `number | boolean | string | null | undefined`.
pub struct PrimitiveValue {
pub:
	kind PrimitiveKind
	b    bool
	num  f64
	str  string
}

pub fn primitive_number(n f64) PrimitiveValue {
	return PrimitiveValue{
		kind: .number
		num:  n
	}
}

pub fn primitive_string(s string) PrimitiveValue {
	return PrimitiveValue{
		kind: .string_
		str:  s
	}
}

pub fn primitive_boolean(b bool) PrimitiveValue {
	return PrimitiveValue{
		kind: .boolean
		b:    b
	}
}

pub fn primitive_null() PrimitiveValue {
	return PrimitiveValue{
		kind: .null
	}
}

// strict_equals is `a === b` (a NaN is not equal to itself).
pub fn (a PrimitiveValue) strict_equals(b PrimitiveValue) bool {
	if a.kind != b.kind {
		return false
	}
	return match a.kind {
		.undefined, .null { true }
		.boolean { a.b == b.b }
		.number { a.num == b.num }
		.string_ { a.str == b.str }
	}
}

// JsxAttribute: a JsxAttribute (`name`, `place`) or a JsxSpreadAttribute, whose `argument` is `place`.
pub struct JsxAttribute {
pub mut:
	is_spread bool
	name      string
	place     &Place
}

// Place is a use or a definition of an identifier.
@[heap]
pub struct Place {
pub mut:
	identifier &Identifier
	effect     Effect
	reactive   bool
	loc        SourceLocation
}

// clone is `{...place}`: another Place of the same Identifier.
pub fn (p &Place) clone() &Place {
	return &Place{
		identifier: p.identifier
		effect:     p.effect
		reactive:   p.reactive
		loc:        p.loc
	}
}

// MutableRange is shared by reference upstream (the identifiers of a scope share the scope's range), so
// it is a reference here too.
@[heap]
pub struct MutableRange {
pub mut:
	start int
	end   int
}

pub enum NonLocalBindingKind {
	import_default
	import_namespace
	import_specifier
	module_local
	global
}

@[heap]
pub struct NonLocalBinding {
pub:
	kind     NonLocalBindingKind
	name     string
	module_  string // imports
	imported string // ImportSpecifier
}

// VariableBinding is what resolveIdentifier gives: an identifier of the function (`identifier` is not
// nil), or a binding from outside.
pub struct VariableBinding {
pub:
	identifier   &Identifier = unsafe { nil }
	binding_kind BindingKind
	non_local    &NonLocalBinding = unsafe { nil }
}

pub enum IdentifierNameKind {
	none_    // null: a temporary
	named    // the variable's own name
	promoted // a temporary that got a name (`#t12`)
}

// IdentifierName: `name.kind == .none_` is upstream's `name === null`.
pub struct IdentifierName {
pub:
	kind  IdentifierNameKind
	value string
}

@[inline]
pub fn (n IdentifierName) is_null() bool {
	return n.kind == .none_
}

// Identifier is a variable or a temporary. Places share it by reference.
@[heap]
pub struct Identifier {
pub mut:
	id             int
	declaration_id int
	name           IdentifierName
	mutable_range  &MutableRange
	scope          &ReactiveScope = unsafe { nil }
	type_          &Type
	loc            SourceLocation
}

pub fn make_temporary_identifier(id int, loc SourceLocation, mut env Environment) &Identifier {
	return &Identifier{
		id:             id
		declaration_id: id
		mutable_range:  &MutableRange{}
		type_:          env.make_type()
		loc:            loc
	}
}

// fork_temporary_identifier is forkTemporaryIdentifier: `{...source}` with another id and an empty range.
pub fn fork_temporary_identifier(id int, source &Identifier) &Identifier {
	return &Identifier{
		id:             id
		declaration_id: source.declaration_id
		name:           source.name
		mutable_range:  &MutableRange{}
		scope:          source.scope
		type_:          source.type_
		loc:            source.loc
	}
}

// clone is `{...identifier}` (the range and the scope stay shared).
pub fn (i &Identifier) clone() &Identifier {
	return &Identifier{
		...*i
	}
}

// make_identifier_name is makeIdentifierName: an error when the name is a reserved word.
pub fn make_identifier_name(name string) !IdentifierName {
	if is_reserved_word(name) {
		return throw_detail(new_diagnostic(
			category:    .syntax
			reason:      'Expected a non-reserved identifier name'
			description: '`${name}` is a reserved word in JavaScript and cannot be used as an identifier name'
		).with(generated_source, 'reserved word'))
	}
	return IdentifierName{
		kind:  .named
		value: name
	}
}

// promote_temporary gives a temporary a name.
pub fn promote_temporary(mut identifier Identifier) ! {
	if !identifier.name.is_null() {
		return invariant_error('Expected a temporary (unnamed) identifier', 'Identifier already has a name, `[object Object]`',
			generated_source)
	}
	identifier.name = IdentifierName{
		kind:  .promoted
		value: '#t${identifier.declaration_id}'
	}
}

pub fn is_promoted_temporary(name string) bool {
	return name.starts_with('#t')
}

// promote_temporary_jsx_tag is promote_temporary for a temporary that is used as a JSX tag.
pub fn promote_temporary_jsx_tag(mut identifier Identifier) ! {
	if !identifier.name.is_null() {
		return invariant_error('Expected a temporary (unnamed) identifier', 'Identifier already has a name, `[object Object]`',
			generated_source)
	}
	identifier.name = IdentifierName{
		kind:  .promoted
		value: '#T${identifier.declaration_id}'
	}
}

pub fn is_promoted_jsx_temporary(name string) bool {
	return name.starts_with('#T')
}

pub enum ValueReason {
	global
	jsx_captured
	hook_captured
	hook_return
	effect
	known_return_signature
	context
	state
	reducer_state
	reactive_function_argument
	other
}

pub fn (r ValueReason) text() string {
	return r.str().replace('_', '-')
}

pub enum ValueKind {
	maybe_frozen
	frozen
	primitive
	global
	mutable
	context
}

pub fn (k ValueKind) text() string {
	return if k == .maybe_frozen { 'maybefrozen' } else { k.str() }
}

// AbstractValue is the kind of a value with the reasons for it and where it comes from.
@[heap]
pub struct AbstractValue {
pub mut:
	kind    ValueKind
	reason  map[int]bool // Set<ValueReason>, by int(reason)
	context []&Place     // Set<Place>, by identity
}

// Effect is the effect with which a value is used.
pub enum Effect {
	unknown
	freeze
	read
	capture
	conditionally_mutate_iterator
	conditionally_mutate
	mutate
	store
}

pub fn (e Effect) text() string {
	return match e {
		.unknown { '<unknown>' }
		.freeze { 'freeze' }
		.read { 'read' }
		.capture { 'capture' }
		.conditionally_mutate_iterator { 'mutate-iterator?' }
		.conditionally_mutate { 'mutate?' }
		.mutate { 'mutate' }
		.store { 'store' }
	}
}

pub fn is_mutable_effect(effect Effect, location SourceLocation) !bool {
	return match effect {
		.capture, .store, .conditionally_mutate, .conditionally_mutate_iterator, .mutate {
			true
		}
		.unknown {
			return invariant_error('Unexpected unknown effect', '', location)
		}
		.read, .freeze {
			false
		}
	}
}

@[heap]
pub struct ReactiveScope {
pub mut:
	id    int
	range &MutableRange
	// dependencies is a Set of objects.
	dependencies []&ReactiveScopeDependency
	// declarations by IdentifierId.
	declarations map[int]ReactiveScopeDeclaration
	// reassignments is a Set<Identifier>, by identity.
	reassignments      []&Identifier
	has_early_return   bool // earlyReturnValue is not null
	early_return_value EarlyReturnValue
	merged             map[int]bool // Set<ScopeId>
	loc                SourceLocation
}

pub struct EarlyReturnValue {
pub mut:
	value &Identifier = unsafe { nil }
	loc   SourceLocation
	label int
}

pub struct ReactiveScopeDeclaration {
pub mut:
	identifier &Identifier
	scope      &ReactiveScope // the scope in which the variable was originally declared
}

// PropertyLiteral is a property name: a string or a number. Compare two with `==`.
pub struct PropertyLiteral {
pub:
	is_number bool
	str       string
	num       f64
}

pub fn property_string(s string) PropertyLiteral {
	return PropertyLiteral{
		str: s
	}
}

pub fn property_number(n f64) PropertyLiteral {
	return PropertyLiteral{
		is_number: true
		num:       n
	}
}

pub fn (p PropertyLiteral) text() string {
	return if p.is_number { js_number_string(p.num) } else { p.str }
}

// is_str: the property is the string `s`.
@[inline]
pub fn (p PropertyLiteral) is_str(s string) bool {
	return !p.is_number && p.str == s
}

pub struct DependencyPathEntry {
pub:
	property PropertyLiteral
	optional bool
	loc      SourceLocation
}

@[heap]
pub struct ReactiveScopeDependency {
pub mut:
	identifier &Identifier
	reactive   bool
	path       []DependencyPathEntry
	loc        SourceLocation
}

pub fn are_equal_paths(a []DependencyPathEntry, b []DependencyPathEntry) bool {
	if a.len != b.len {
		return false
	}
	return is_sub_path(a, b)
}

pub fn is_sub_path(subpath []DependencyPathEntry, path []DependencyPathEntry) bool {
	if subpath.len > path.len {
		return false
	}
	for i, item in subpath {
		if item.property != path[i].property || item.optional != path[i].optional {
			return false
		}
	}
	return true
}

pub fn is_sub_path_ignoring_optionals(subpath []DependencyPathEntry, path []DependencyPathEntry) bool {
	if subpath.len > path.len {
		return false
	}
	for i, item in subpath {
		if item.property != path[i].property {
			return false
		}
	}
	return true
}

// get_place_scope is the scope of a place if the instruction `id` is in it, or nil.
@[unsafe]
pub fn get_place_scope(id int, place &Place) &ReactiveScope {
	scope := place.identifier.scope
	if !isnil(scope) && id >= scope.range.start && id < scope.range.end {
		return scope
	}
	return unsafe { nil }
}

// ---------------------------------------------------------------------------- the types of identifiers

pub fn is_object_method_type(id &Identifier) bool {
	return id.type_.kind == .object_method
}

pub fn is_object_type(id &Identifier) bool {
	return id.type_.kind == .object
}

pub fn is_primitive_type(id &Identifier) bool {
	return id.type_.kind == .primitive
}

pub fn is_plain_object_type(id &Identifier) bool {
	return id.type_.is_object('BuiltInObject')
}

pub fn is_array_type(id &Identifier) bool {
	return id.type_.is_object('BuiltInArray')
}

pub fn is_map_type(id &Identifier) bool {
	return id.type_.is_object('BuiltInMap')
}

pub fn is_set_type(id &Identifier) bool {
	return id.type_.is_object('BuiltInSet')
}

pub fn is_props_type(id &Identifier) bool {
	return id.type_.is_object('BuiltInProps')
}

pub fn is_ref_value_type(id &Identifier) bool {
	return id.type_.is_object('BuiltInRefValue')
}

pub fn is_use_ref_type(id &Identifier) bool {
	return id.type_.is_object('BuiltInUseRefId')
}

pub fn is_use_state_type(id &Identifier) bool {
	return id.type_.is_object('BuiltInUseState')
}

pub fn is_jsx_type(t &Type) bool {
	return t.is_object('BuiltInJsx')
}

pub fn is_ref_or_ref_value(id &Identifier) bool {
	return is_use_ref_type(id) || is_ref_value_type(id)
}

pub fn is_ref_or_ref_like_mutable_type(t &Type) bool {
	return t.is_object('BuiltInUseRefId') || t.is_object('ReanimatedSharedValueId')
}

pub fn is_set_state_type(id &Identifier) bool {
	return id.type_.is_function('BuiltInSetState')
}

pub fn is_use_action_state_type(id &Identifier) bool {
	return id.type_.is_object('BuiltInUseActionState')
}

pub fn is_start_transition_type(id &Identifier) bool {
	return id.type_.is_function('BuiltInStartTransition')
}

pub fn is_use_optimistic_type(id &Identifier) bool {
	return id.type_.is_object('BuiltInUseOptimistic')
}

pub fn is_set_optimistic_type(id &Identifier) bool {
	return id.type_.is_function('BuiltInSetOptimistic')
}

pub fn is_set_action_state_type(id &Identifier) bool {
	return id.type_.is_function('BuiltInSetActionState')
}

pub fn is_use_reducer_type(id &Identifier) bool {
	return id.type_.is_function('BuiltInUseReducer')
}

pub fn is_dispatcher_type(id &Identifier) bool {
	return id.type_.is_function('BuiltInDispatch')
}

pub fn is_effect_event_function_type(id &Identifier) bool {
	return id.type_.is_function('BuiltInEffectEventFunction')
}

pub fn is_stable_type(id &Identifier) bool {
	return is_set_state_type(id) || is_set_action_state_type(id) || is_dispatcher_type(id)
		|| is_use_ref_type(id) || is_start_transition_type(id) || is_set_optimistic_type(id)
}

pub fn is_stable_type_container(id &Identifier) bool {
	if id.type_.kind != .object {
		return false
	}
	return is_use_state_type(id) || is_use_action_state_type(id) || is_use_reducer_type(id)
		|| is_use_optimistic_type(id) || id.type_.is_object('BuiltInUseTransition')
}

pub fn evaluates_to_stable_type_or_container(env &Environment, instr &Instruction) !bool {
	value := instr.value
	if value.kind == .call_expression || value.kind == .method_call {
		callee := if value.kind == .call_expression { value.callee } else { value.property }
		kind := get_hook_kind(env, callee.identifier)!
		return kind in [.use_state, .use_reducer, .use_action_state, .use_ref, .use_transition,
			.use_optimistic]
	}
	return false
}

pub fn is_use_effect_hook_type(id &Identifier) bool {
	return id.type_.is_function('BuiltInUseEffectHook')
}

pub fn is_use_layout_effect_hook_type(id &Identifier) bool {
	return id.type_.is_function('BuiltInUseLayoutEffectHook')
}

pub fn is_use_insertion_effect_hook_type(id &Identifier) bool {
	return id.type_.is_function('BuiltInUseInsertionEffectHook')
}

pub fn is_use_effect_event_type(id &Identifier) bool {
	return id.type_.is_function('BuiltInUseEffectEvent')
}

pub fn is_use_context_hook_type(id &Identifier) bool {
	return id.type_.is_function('BuiltInUseContextHook')
}

pub fn is_use_operator(id &Identifier) bool {
	return id.type_.is_function('BuiltInUseOperator')
}

// get_hook_kind is the kind of hook of an identifier's type; .none_ when it is not a hook.
pub fn get_hook_kind(env &Environment, id &Identifier) !HookKind {
	return get_hook_kind_for_type(env, id.type_)
}

pub fn get_hook_kind_for_type(env &Environment, t &Type) !HookKind {
	if t.kind == .function {
		signature := unsafe { env.get_function_signature(t)! }
		if !isnil(signature) {
			return signature.hook_kind
		}
	}
	return .none_
}
