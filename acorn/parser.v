module acorn

// A port of acorn 8.19.2 and of @sveltejs/acorn-typescript 1.0.13, the parsers of the Svelte 5.63.0
// compiler, as the compiler uses them: module code (strict), ecmaVersion 16, TypeScript without JSX.
// The functions keep acorn's names and order, since what a rejected text gives is the first error the
// parser meets. A function that acorn-typescript overrides has acorn's version as base_…, and its own
// as ts_… (ts_*.v). Positions are byte offsets.

// SyntaxError is what `raise` throws: acorn's message, without the position it adds, and where.
pub struct SyntaxError {
	Error
pub:
	pos     int
	message string
}

pub fn (e SyntaxError) msg() string {
	return e.message
}

// InvalidTemplateEscape is INVALID_TEMPLATE_ESCAPE_ERROR.
struct InvalidTemplateEscape {
	Error
}

const scope_top = 1
const scope_function = 2
const scope_async = 4
const scope_generator = 8
const scope_arrow = 16
const scope_simple_catch = 32
const scope_super = 64
const scope_direct_super = 128
const scope_class_static_block = 256
const scope_class_field_init = 512
const scope_switch = 1024
const scope_var = scope_top | scope_function | scope_class_static_block

fn function_flags(is_async bool, generator bool) int {
	return scope_function | (if is_async { scope_async } else { 0 }) | (if generator {
		scope_generator
	} else {
		0
	})
}

const bind_none = 0
const bind_var = 1
const bind_lexical = 2
const bind_function = 3
const bind_simple_catch = 4
const bind_outside = 5

struct Scope {
	flags int
mut:
	var_      []string
	lexical   []string
	functions []string
	// acorn-typescript's
	types []string
	enums []string
}

struct Label {
mut:
	name            string // '' for the label of a loop or a switch
	kind            string // loop, switch or ''
	statement_start int = -1
}

struct PrivateNames {
mut:
	// The last one of a name is what it is declared as (`states`).
	declared []string
	states   []string
	used     []int // PrivateIdentifier nodes
}

fn (n PrivateNames) state(name string) string {
	for i := n.declared.len - 1; i >= 0; i-- {
		if n.declared[i] == name {
			return n.states[i]
		}
	}
	return ''
}

// ForInit is the forInit argument: false, true or "await".
enum ForInit as u8 {
	no
	yes
	await_
}

// DestructuringErrors: `absent` stands for the argument a caller leaves out (Parser.no_refs), in which
// nothing is written.
struct DestructuringErrors {
	absent bool
mut:
	shorthand_assign     int = -1
	trailing_comma       int = -1
	parenthesized_assign int = -1
	parenthesized_bind   int = -1
	double_proto         int = -1
}

// NameHash is checkClashes: the names of the parameters already seen, when they are checked.
struct NameHash {
	active bool
mut:
	names []string
}

// Value is the value of the current token.
struct Value {
	s string
	n f64
	// null: the value is null (or, for a template, cooked is).
	null bool
	// bigint: the decimal digits of a BigInt.
	bigint string
	// flags: those of a regular expression, whose pattern is `s`.
	flags string
}

@[heap]
pub struct Parser {
	input string
	ts    bool
pub mut:
	nodes    []Node
	comments []Comment
	// comments_before: how many comments the caller has before those of `comments` (add_comments).
	comments_before int
	// var_only: `let`, `const` and `class` declare as `var` does.
	var_only bool
mut:
	pos            int
	typ            TT = .eof
	value          Value
	start          int
	end            int
	contains_esc   bool
	last_tok_start int
	last_tok_end   int
	context        []Ctx
	expr_allowed   bool = true
	strict         bool = true

	potential_arrow_at           int = -1
	potential_arrow_in_for_await bool
	statement_start              int = -1
	yield_pos                    int
	await_pos                    int
	await_ident_pos              int

	labels              []Label
	exports             map[string]bool
	scopes              []Scope
	private_names       []PrivateNames
	in_template_element bool
	// has_exports: `exports` is of the statements parsed, whose names acorn checks.
	has_exports bool
	// preserve_parens is the option of the same name.
	preserve_parens bool
	// each: the expression is an `{#each}` block's (the Svelte compiler's TSParser).
	each       bool
	no_refs    DestructuringErrors = DestructuringErrors{
		absent: true
	}
	no_clashes NameHash

	// acorn-typescript's
	is_lookahead            bool
	is_ambient              bool
	in_abstract_class       bool
	in_type                 bool
	in_disallow_conditional bool
	maybe_in_arrow_params   bool
	arrow_return_type       int = -1
	async_arrow_return_type int = -1
	missing_paren           bool
	// parenthesized: a ParenthesizedExpression was made.
	parenthesized bool
	outer_kind    string
	decorators    [][]int
}

// new_parser is a parser of `input` from byte `pos` on; `nodes` are those it adds to.
pub fn new_parser(input string, pos int, ts bool, nodes []Node) &Parser {
	mut p := &Parser{
		input:          input
		ts:             ts
		nodes:          nodes
		pos:            pos
		start:          pos
		end:            pos
		last_tok_start: pos
		last_tok_end:   pos
		context:        [Ctx.b_stat]
	}
	if ts {
		p.decorators << []int{}
	}
	if pos == 0 && input.starts_with('#!') {
		p.skip_line_comment(2)
	}
	p.enter_scope(scope_top)
	return p
}

fn (p &Parser) error_at(pos int, message string) IError {
	return SyntaxError{
		pos:     pos
		message: message
	}
}

fn (p &Parser) unexpected() IError {
	return p.error_at(p.start, 'Unexpected token')
}

fn (p &Parser) unexpected_at(pos int) IError {
	return p.error_at(pos, 'Unexpected token')
}

// ---------------------------------------------------------------------------------------------
// The scopes the parser is in (state.js).

fn (p &Parser) current_var_scope() &Scope {
	for i := p.scopes.len - 1; i > 0; i-- {
		if p.scopes[i].flags & (scope_var | scope_class_field_init | scope_class_static_block) != 0 {
			return &p.scopes[i]
		}
	}
	return &p.scopes[0]
}

fn (p &Parser) current_this_scope() &Scope {
	for i := p.scopes.len - 1; i > 0; i-- {
		flags := p.scopes[i].flags
		if flags & (scope_var | scope_class_field_init | scope_class_static_block) != 0
			&& flags & scope_arrow == 0 {
			return &p.scopes[i]
		}
	}
	return &p.scopes[0]
}

fn (p &Parser) in_function() bool {
	return p.current_var_scope().flags & scope_function != 0
}

fn (p &Parser) in_generator() bool {
	return p.current_var_scope().flags & scope_generator != 0
}

fn (p &Parser) in_async() bool {
	return p.current_var_scope().flags & scope_async != 0
}

fn (p &Parser) can_await() bool {
	for i := p.scopes.len - 1; i >= 0; i-- {
		flags := p.scopes[i].flags
		if flags & (scope_class_static_block | scope_class_field_init) != 0 {
			return false
		}
		if flags & scope_function != 0 {
			return flags & scope_async != 0
		}
	}
	return true
}

fn (p &Parser) allow_super() bool {
	return p.current_this_scope().flags & scope_super != 0
}

fn (p &Parser) allow_direct_super() bool {
	return p.current_this_scope().flags & scope_direct_super != 0
}

fn (p &Parser) treat_functions_as_var() bool {
	return treat_functions_as_var_in(p.scopes.last())
}

fn (p &Parser) allow_new_dot_target() bool {
	for i := p.scopes.len - 1; i >= 0; i-- {
		flags := p.scopes[i].flags
		if flags & (scope_class_static_block | scope_class_field_init) != 0
			|| (flags & scope_function != 0 && flags & scope_arrow == 0) {
			return true
		}
	}
	return false
}

fn (p &Parser) in_class_static_block() bool {
	return p.current_var_scope().flags & scope_class_static_block != 0
}

// ---------------------------------------------------------------------------------------------
// Nodes (node.js).

fn (mut p Parser) start_node() int {
	return p.start_node_at(p.start)
}

fn (mut p Parser) start_node_at(pos int) int {
	p.nodes << Node{
		start: pos
		end:   0
	}
	return p.nodes.len - 1
}

fn (mut p Parser) finish_node(node int, typ string) int {
	// acorn-typescript finishes a node once.
	if p.ts && p.nodes[node].typ != '' && p.nodes[node].end != 0 {
		return node
	}
	return p.finish_node_at(node, typ, p.last_tok_end)
}

fn (mut p Parser) finish_node_at(node int, typ string, pos int) int {
	p.nodes[node].typ = typ
	p.nodes[node].end = pos
	return node
}

fn (mut p Parser) copy_node(node int) int {
	n := p.nodes[node]
	p.nodes << Node{
		...n
		props: n.props.clone()
	}
	return p.nodes.len - 1
}

@[inline]
pub fn (p &Parser) type_of(node int) string {
	return if node < 0 { '' } else { p.nodes[node].typ }
}

@[inline]
pub fn (p &Parser) start_of(node int) int {
	return p.nodes[node].start
}

@[inline]
pub fn (p &Parser) end_of(node int) int {
	return p.nodes[node].end
}

fn (p &Parser) prop(node int, key Key) ?P {
	if node < 0 {
		return none
	}
	for q in p.nodes[node].props {
		if q.key == key {
			return q
		}
	}
	return none
}

fn (p &Parser) has(node int, key Key) bool {
	p.prop(node, key) or { return false }
	return true
}

pub fn (p &Parser) get(node int, key Key) int {
	q := p.prop(node, key) or { return -1 }
	return if q.kind == .node { q.idx } else { -1 }
}

pub fn (p &Parser) list(node int, key Key) []int {
	q := p.prop(node, key) or { return [] }
	return if q.kind == .list { q.list } else { [] }
}

pub fn (p &Parser) text(node int, key Key) string {
	q := p.prop(node, key) or { return '' }
	return if q.kind == .str { q.s } else { '' }
}

fn (p &Parser) flag(node int, key Key) bool {
	q := p.prop(node, key) or { return false }
	return q.kind == .boolean && q.b
}

fn (p &Parser) name_of(node int) string {
	return p.text(node, .name)
}

fn (mut p Parser) set(node int, prop P) {
	for k, q in p.nodes[node].props {
		if q.key == prop.key {
			p.nodes[node].props[k] = prop
			return
		}
	}
	p.nodes[node].props << prop
}

fn (mut p Parser) remove(node int, key Key) {
	for k, q in p.nodes[node].props {
		if q.key == key {
			p.nodes[node].props.delete(k)
			return
		}
	}
}

fn (mut p Parser) set_node(node int, key Key, value int) {
	p.set(node, P{
		key:  key
		kind: if value < 0 { PK.null_ } else { PK.node }
		idx:  value
	})
}

fn (mut p Parser) set_list(node int, key Key, value []int) {
	p.set(node, P{
		key:  key
		kind: .list
		list: value
	})
}

fn (mut p Parser) set_str(node int, key Key, value string) {
	p.set(node, P{
		key:  key
		kind: .str
		s:    value
	})
}

fn (mut p Parser) set_flag(node int, key Key, value bool) {
	p.set(node, P{
		key:  key
		kind: .boolean
		b:    value
	})
}

fn (mut p Parser) set_null(node int, key Key) {
	p.set(node, P{
		key:  key
		kind: .null_
	})
}

// ---------------------------------------------------------------------------------------------
// Scope tracking (scope.js).

fn (mut p Parser) enter_scope(flags int) {
	p.scopes << Scope{
		flags: flags
	}
}

fn (mut p Parser) exit_scope() {
	p.scopes.pop()
}

fn treat_functions_as_var_in(scope &Scope) bool {
	return scope.flags & scope_function != 0
}

fn (mut p Parser) declare_name(name string, given int, pos int) ! {
	binding := if p.var_only && given == bind_lexical { bind_var } else { given }
	if p.ts {
		p.ts_declare_name(name, binding, pos)!
		return
	}
	p.base_declare_name(name, binding, pos)!
}

fn (mut p Parser) base_declare_name(name string, binding int, pos int) ! {
	mut redeclared := false
	top := p.scopes.len - 1
	match binding {
		bind_lexical {
			redeclared = name in p.scopes[top].lexical || name in p.scopes[top].functions
				|| name in p.scopes[top].var_
			p.scopes[top].lexical << name
		}
		bind_simple_catch {
			p.scopes[top].lexical << name
		}
		bind_function {
			redeclared = if p.treat_functions_as_var() {
				name in p.scopes[top].lexical
			} else {
				name in p.scopes[top].lexical || name in p.scopes[top].var_
			}
			p.scopes[top].functions << name
		}
		else {
			for i := top; i >= 0; i-- {
				if (name in p.scopes[i].lexical && !(p.scopes[i].flags & scope_simple_catch != 0
					&& p.scopes[i].lexical[0] == name)) || (!treat_functions_as_var_in(&p.scopes[i])
					&& name in p.scopes[i].functions) {
					redeclared = true
					break
				}
				p.scopes[i].var_ << name
				if p.scopes[i].flags & scope_var != 0 {
					break
				}
			}
		}
	}
	if redeclared {
		return p.error_at(pos, "Identifier '${name}' has already been declared")
	}
}

// ---------------------------------------------------------------------------------------------
// parseutil.js

// strict_directive tells whether a directive prologue with `use strict` starts at `from`.
fn (p &Parser) strict_directive(from int) bool {
	input := p.input
	mut start := from
	for {
		start = skip_whitespace(input, start)
		if start >= input.len || (input[start] != `'` && input[start] != `"`) {
			return false
		}
		quote := input[start]
		mut end := start + 1
		for end < input.len && input[end] != quote {
			end += if input[end] == `\\` { 2 } else { 1 }
		}
		if end >= input.len {
			return false
		}
		literal := input[start + 1..end]
		end++
		if literal == 'use strict' {
			after := skip_whitespace(input, end)
			if after == input.len {
				return true
			}
			next := input[after]
			second := if after + 1 < input.len { input[after + 1] } else { u8(0) }
			return next == `;` || next == `}` || (has_line_break(input, end, after)
				&& !(next in [`(`, `\``, `.`, `[`, `/`, `*`, `%`, `<`, `>`, `=`, `,`, `?`, `^`,
					`&`]
					|| ((next == `+` || next == `-`) && second != next) || (next == `!` && second == `=`)
					|| (next == `i` && p.keyword_op_at(after))))
		}
		start = skip_whitespace(input, end)
		if start < input.len && input[start] == `;` {
			start++
		}
	}
	return false
}

// keyword_op_at: the word at `pos` is `in` or `instanceof`.
fn (p &Parser) keyword_op_at(pos int) bool {
	mut end := pos + 1
	for {
		code, n := code_point_at(p.input, end)
		if n == 0 || !is_identifier_char(code) {
			break
		}
		end += n
	}
	if end < p.input.len && p.input[end] == `\\` {
		return false
	}
	return p.input[pos..end] in ['in', 'instanceof']
}

fn (mut p Parser) eat(typ TT) !bool {
	if p.typ != typ {
		return false
	}
	p.next(false)!
	return true
}

fn (p &Parser) is_contextual(name string) bool {
	return p.typ == .name && p.value.s == name && !p.contains_esc
}

fn (mut p Parser) eat_contextual(name string) !bool {
	if typ := ts_word_types[name] {
		if p.ts {
			if p.typ != typ || p.contains_esc {
				return false
			}
			p.next(false)!
			return true
		}
	}
	if !p.is_contextual(name) {
		return false
	}
	p.next(false)!
	return true
}

fn (mut p Parser) expect_contextual(name string) ! {
	if !p.eat_contextual(name)! {
		return p.unexpected()
	}
}

fn (p &Parser) line_break_before() bool {
	return has_line_break(p.input, p.last_tok_end, p.start)
}

fn (p &Parser) can_insert_semicolon() bool {
	return p.typ == .eof || p.typ == .brace_r || p.line_break_before()
}

fn (mut p Parser) semicolon() ! {
	if !p.eat(.semi)! && !p.can_insert_semicolon() {
		return p.unexpected()
	}
}

fn (mut p Parser) after_trailing_comma(typ TT, not_next bool) !bool {
	if p.typ != typ {
		return false
	}
	if !not_next {
		p.next(false)!
	}
	return true
}

fn (mut p Parser) expect(typ TT) ! {
	if p.typ != typ {
		return p.unexpected()
	}
	p.next(false)!
}

const rest_comma_message = 'Comma is not permitted after the rest element'

// raise_rest_comma raises the error of a comma after a rest element, except where acorn-typescript
// takes it: before the `)` of an ambient declaration.
fn (mut p Parser) raise_rest_comma(pos int) ! {
	if p.ts && p.is_ambient && p.typ == .comma && p.lookahead_char_code() == int(`)`) {
		p.next(false)!
		return
	}
	return p.error_at(pos, rest_comma_message)
}

fn (mut p Parser) check_pattern_errors(refs DestructuringErrors, is_assign bool) ! {
	if refs.absent {
		return
	}
	if refs.trailing_comma > -1 {
		p.raise_rest_comma(refs.trailing_comma)!
	}
	parens := if is_assign { refs.parenthesized_assign } else { refs.parenthesized_bind }
	if parens > -1 {
		return p.error_at(parens, if is_assign {
			'Assigning to rvalue'
		} else {
			'Parenthesized pattern'
		})
	}
}

// has_expression_errors is checkExpressionErrors(refs) without andThrow.
fn (p &Parser) has_expression_errors(refs DestructuringErrors) bool {
	return !refs.absent && (refs.shorthand_assign >= 0 || refs.double_proto >= 0)
}

fn (mut p Parser) check_expression_errors(refs DestructuringErrors) ! {
	if refs.absent {
		return
	}
	if refs.shorthand_assign >= 0 {
		return p.error_at(refs.shorthand_assign, 'Shorthand property assignments are valid only in destructuring patterns')
	}
	if refs.double_proto >= 0 {
		return p.error_at(refs.double_proto, 'Redefinition of __proto__ property')
	}
}

fn (mut p Parser) check_yield_await_in_default_params() ! {
	if p.yield_pos != 0 && (p.await_pos == 0 || p.yield_pos < p.await_pos) {
		return p.error_at(p.yield_pos, 'Yield expression cannot be a default value')
	}
	if p.await_pos != 0 {
		return p.error_at(p.await_pos, 'Await expression cannot be a default value')
	}
}

fn (p &Parser) is_simple_assign_target(expr int) bool {
	target := if p.ts { p.ts_unwrap(expr) } else { expr }
	typ := p.type_of(target)
	if typ == 'ParenthesizedExpression' {
		return p.is_simple_assign_target(p.get(target, .expression))
	}
	return typ == 'Identifier' || typ == 'MemberExpression'
}
