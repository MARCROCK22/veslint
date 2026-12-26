module acorn

// The types of @sveltejs/acorn-typescript 1.0.13 (index.ts), and the state its tryParse goes back to.

// Crash is an exception of acorn-typescript that is not a SyntaxError: no tryParse takes it.
struct Crash {
	Error
	message string
}

fn (e Crash) msg() string {
	return e.message
}

fn cannot_read(property string) IError {
	return Crash{
		message: "Cannot read properties of null (reading '${property}')"
	}
}

// checkpoint is beginParseEffectScope: all the state of the parser but its nodes.
fn (p &Parser) checkpoint() &Parser {
	return &Parser{
		...*p
		context:       p.context.clone()
		labels:        p.labels.clone()
		scopes:        p.scopes.clone()
		private_names: p.private_names.clone()
		decorators:    p.decorators.clone()
	}
}

// restore goes back to a state. The nodes made since then stay, without anything that refers to them.
fn (mut p Parser) restore(state &Parser) {
	p.comments = state.comments
	p.pos = state.pos
	p.typ = state.typ
	p.value = state.value
	p.start = state.start
	p.end = state.end
	p.contains_esc = state.contains_esc
	p.last_tok_start = state.last_tok_start
	p.last_tok_end = state.last_tok_end
	p.context = state.context.clone()
	p.expr_allowed = state.expr_allowed
	p.strict = state.strict
	p.potential_arrow_at = state.potential_arrow_at
	p.potential_arrow_in_for_await = state.potential_arrow_in_for_await
	p.yield_pos = state.yield_pos
	p.await_pos = state.await_pos
	p.await_ident_pos = state.await_ident_pos
	p.labels = state.labels.clone()
	p.scopes = state.scopes.clone()
	p.private_names = state.private_names.clone()
	p.decorators = state.decorators.clone()
	p.is_lookahead = state.is_lookahead
	p.is_ambient = state.is_ambient
	p.in_abstract_class = state.in_abstract_class
	p.in_type = state.in_type
	p.in_disallow_conditional = state.in_disallow_conditional
	p.maybe_in_arrow_params = state.maybe_in_arrow_params
	p.arrow_return_type = state.arrow_return_type
	p.async_arrow_return_type = state.async_arrow_return_type
	p.outer_kind = state.outer_kind
}

// rollback is what tryParse does with an error: a SyntaxError takes the parser back to `state`, any
// other goes on.
fn (mut p Parser) rollback(state &Parser, err IError) ! {
	if err is Crash {
		return err
	}
	p.restore(state)
}

// LookaheadState is what lookahead() tells of a token.
struct LookaheadState {
	typ          TT
	value        string
	contains_esc bool
}

fn (s LookaheadState) is_contextual(name string) bool {
	return s.typ == .name && s.value == name && !s.contains_esc
}

fn (mut p Parser) lookahead(count int) !LookaheadState {
	pos, value, typ, expr_allowed := p.pos, p.value, p.typ, p.expr_allowed
	start, end, contains_esc := p.start, p.end, p.contains_esc
	last_tok_start, last_tok_end := p.last_tok_start, p.last_tok_end
	context, is_lookahead := p.context, p.is_lookahead
	p.value = Value{
		null: true
	}
	p.context = [p.cur_context()]
	p.is_lookahead = true
	mut failure := ''
	mut failed_at := -1
	for _ in 0 .. count {
		p.next_token() or {
			failure = err.msg()
			failed_at = if err is SyntaxError { err.pos } else { no_pos }
			break
		}
	}
	state := LookaheadState{
		typ:          p.typ
		value:        p.value.s
		contains_esc: p.contains_esc
	}
	p.pos, p.value, p.typ, p.expr_allowed = pos, value, typ, expr_allowed
	p.start, p.end, p.contains_esc = start, end, contains_esc
	p.last_tok_start, p.last_tok_end = last_tok_start, last_tok_end
	p.context, p.is_lookahead = context, is_lookahead
	if failed_at != -1 {
		return p.error_at(failed_at, failure)
	}
	return state
}

@[inline]
fn (p &Parser) next_token_start() int {
	return skip_whitespace(p.input, p.pos)
}

// lookahead_char_code is the character the next token starts with (0 at the end).
@[inline]
fn (p &Parser) lookahead_char_code() int {
	return int(p.byte_at(p.next_token_start()))
}

fn (p &Parser) is_unparsed_contextual(at int, name string) bool {
	if !starts_at(p.input, at, name) {
		return false
	}
	code, _ := code_point_at(p.input, at + name.len)
	return !(is_identifier_char(code) || code > 0xffff)
}

fn (p &Parser) is_lookahead_contextual(name string) bool {
	return p.is_unparsed_contextual(p.next_token_start(), name)
}

@[inline]
fn (p &Parser) is_ts_word(typ TT) bool {
	return p.typ == typ && !p.contains_esc
}

// is_line_terminator eats a semicolon.
fn (mut p Parser) is_line_terminator() !bool {
	return p.eat(.semi)! || p.can_insert_semicolon()
}

// has_following_line_break: no other token follows the current one in its line.
fn (p &Parser) has_following_line_break() bool {
	s := p.input
	mut i := p.end
	for i < s.len {
		if new_line_len(s, i) > 0 {
			return true
		}
		c := s[i]
		if c == ` ` || c == `\t` || c == 11 || c == 12 {
			i++
		} else if c == `/` && i + 1 < s.len && s[i + 1] == `/` {
			i += 2
			for i < s.len && new_line_len(s, i) == 0 {
				i++
			}
		} else if c == `/` && i + 1 < s.len && s[i + 1] == `*` {
			end := s.index_after('*/', i + 2) or { return true }
			if has_line_break(s, i, end) {
				return true
			}
			i = end + 2
		} else if c >= 0x80 {
			code, n := code_point_at(s, i)
			if code != 0xa0 && !is_non_ascii_whitespace(code) {
				return false
			}
			i += n
		} else {
			return false
		}
	}
	return true
}

fn (mut p Parser) re_scan_lt_gt() {
	if p.typ == .relational {
		p.pos--
		code, _ := code_point_at(p.input, p.pos)
		p.read_token_lt_gt(code)
	}
}

fn (mut p Parser) re_scan_lt() TT {
	if p.typ == .bit_shift {
		p.pos -= 2
		p.finish_op(.relational, 1)
	}
	return p.typ
}

@[inline]
fn (p &Parser) ts_match_left_relational() bool {
	return p.typ == .relational && p.value.s == '<'
}

@[inline]
fn (p &Parser) ts_match_right_relational() bool {
	return p.typ == .relational && p.value.s == '>'
}

fn (p &Parser) is_this_param(param int) bool {
	return p.type_of(param) == 'Identifier' && p.name_of(param) == 'this'
}

// column_pos is the position `raise(startLoc.column, …)` tells: the column of byte `pos` in its line,
// taken for a position.
fn (p &Parser) column_pos(pos int) int {
	mut line := pos
	for line > 0 {
		mut before := line - 1
		for before > 0 && p.input[before] & 0xc0 == 0x80 {
			before--
		}
		if new_line_len(p.input, before) > 0 {
			break
		}
		line = before
	}
	mut units := 0
	for i := line; i < pos; {
		code, n := code_point_at(p.input, i)
		units += if code > 0xffff { 2 } else { 1 }
		i += n
	}
	mut at := 0
	for units > 0 && at < p.input.len {
		code, n := code_point_at(p.input, at)
		units -= if code > 0xffff { 2 } else { 1 }
		at += n
	}
	return at
}

// ---------------------------------------------------------------------------------------------
// Modifiers.

const modifier_on_type_member = "({ modifier }) => `'\${modifier}' modifier cannot appear on a type member.`"
const modifier_on_type_parameter = "({ modifier }) => `'\${modifier}' modifier cannot appear on a type parameter.`"
const modifier_on_type_parameter_positions = "({ modifier }) => `'\${modifier}' modifier can only appear on a type parameter of a class, interface or type alias.`"

struct Modifiers {
mut:
	accessibility string
	names         []string
}

fn (m Modifiers) has(name string) bool {
	return if name == 'accessibility' { m.accessibility != '' } else { name in m.names }
}

fn modifier_key(name string) Key {
	return match name {
		'static' { .static_ }
		'abstract' { .abstract_ }
		'readonly' { .readonly }
		'declare' { .declare }
		'override' { .override }
		'accessor' { .accessor }
		'in' { .in_ }
		'out' { .out }
		else { .const_ }
	}
}

// ts_token_can_follow_modifier is tsTokenCanFollowModifier.
fn (p &Parser) ts_token_can_follow_modifier() bool {
	return (p.typ in [.bracket_l, .brace_l, .star, .ellipsis, .private_id]
		|| token_is_literal_property_name(p.typ)) && !p.line_break_before()
}

fn (p &Parser) ts_is_start_of_static_blocks() bool {
	return p.is_contextual('static') && p.lookahead_char_code() == int(`{`)
}

fn (mut p Parser) ts_parse_modifier(allowed []string, disallowed []string, stop_on_static_block bool) !string {
	modifier := p.value.s
	if modifier == '' || p.typ == .regexp || p.contains_esc
		|| (modifier !in allowed && modifier !in disallowed)
		|| (stop_on_static_block && p.ts_is_start_of_static_blocks()) {
		return ''
	}
	state := p.checkpoint()
	p.next(true)!
	if p.ts_token_can_follow_modifier() {
		return modifier
	}
	p.restore(state)
	return ''
}

fn (mut p Parser) ts_enforce_order(m Modifiers, start int, modifier string, before string, after string) ! {
	if modifier == before && m.has(after) {
		return p.error_at(p.column_pos(start), "'${before}' modifier must precede '${after}' modifier.")
	}
}

fn (mut p Parser) ts_incompatible(m Modifiers, start int, modifier string, mod1 string, mod2 string) ! {
	if (m.has(mod1) && modifier == mod2) || (m.has(mod2) && modifier == mod1) {
		return p.error_at(p.column_pos(start), "'${mod1}' modifier cannot be used with '${mod2}' modifier.")
	}
}

// ts_parse_modifiers is tsParseModifiers. `template` is the errorTemplate, which is a function that
// acorn-typescript raises without calling it: its text is the message.
fn (mut p Parser) ts_parse_modifiers(allowed []string, disallowed []string, stop_on_static_block bool, template string) !Modifiers {
	mut m := Modifiers{}
	for {
		start := p.start
		modifier := p.ts_parse_modifier(allowed, disallowed, stop_on_static_block)!
		if modifier == '' {
			break
		}
		if modifier in ['private', 'public', 'protected'] {
			if m.accessibility != '' {
				return p.error_at(p.start, 'Accessibility modifier already seen.')
			}
			for after in ['override', 'static', 'readonly', 'accessor'] {
				p.ts_enforce_order(m, start, modifier, modifier, after)!
			}
			m.accessibility = modifier
		} else {
			if modifier in m.names {
				return p.error_at(p.start, "Duplicate modifier: '${modifier}'.")
			}
			match modifier {
				'in', 'out' {
					p.ts_enforce_order(m, start, modifier, 'in', 'out')!
				}
				'accessor' {
					p.ts_incompatible(m, start, modifier, 'accessor', 'readonly')!
					p.ts_incompatible(m, start, modifier, 'accessor', 'override')!
				}
				'const' {}
				else {
					p.ts_enforce_order(m, start, modifier, 'static', 'readonly')!
					p.ts_enforce_order(m, start, modifier, 'static', 'override')!
					p.ts_enforce_order(m, start, modifier, 'override', 'readonly')!
					p.ts_enforce_order(m, start, modifier, 'abstract', 'override')!
					p.ts_incompatible(m, start, modifier, 'declare', 'override')!
					p.ts_incompatible(m, start, modifier, 'static', 'abstract')!
				}
			}
			m.names << modifier
		}
		if modifier in disallowed {
			return p.error_at(p.start, template)
		}
	}
	return m
}

fn (mut p Parser) set_modifiers(node int, m Modifiers) {
	if m.accessibility != '' {
		p.set_str(node, .accessibility, m.accessibility)
	}
	for name in m.names {
		p.set_flag(node, modifier_key(name), true)
	}
}

// ---------------------------------------------------------------------------------------------
// Type parameters and arguments.

// ParameterModifiers is the parseModifiers argument of tsParseTypeParameters.
enum ParameterModifiers as u8 {
	no_modifiers
	const_
	class_
	in_out
}

const not_on_type_parameters = ['public', 'private', 'protected', 'readonly', 'declare', 'abstract',
	'override']

fn (mut p Parser) ts_parse_type_parameter(modifiers ParameterModifiers) !int {
	node := p.start_node()
	m := match modifiers {
		.no_modifiers {
			p.ts_parse_modifiers([], ['in', 'out'], false, modifier_on_type_parameter_positions)!
		}
		.const_ {
			p.ts_parse_modifiers(['const'], ['in', 'out'], false, modifier_on_type_parameter_positions)!
		}
		.class_ {
			p.ts_parse_modifiers(['const', 'in', 'out'], not_on_type_parameters, false, modifier_on_type_parameter)!
		}
		.in_out {
			p.ts_parse_modifiers(['in', 'out'], not_on_type_parameters, false, modifier_on_type_parameter)!
		}
	}
	p.set_modifiers(node, m)
	p.ts_parse_type_parameter_name(node)!
	p.set_node(node, .constraint, p.ts_eat_then_parse_type(.k_extends)!)
	p.set_node(node, .default_, p.ts_eat_then_parse_type(.eq)!)
	return p.finish_node(node, 'TSTypeParameter')
}

fn (mut p Parser) ts_parse_type_parameter_name(node int) ! {
	id := p.parse_ident(false)!
	p.set_str(node, .name, p.name_of(id))
}

fn (mut p Parser) ts_parse_type_parameters(modifiers ParameterModifiers) !int {
	node := p.start_node()
	if !p.ts_match_left_relational() {
		return p.unexpected()
	}
	p.next(false)!
	params := p.ts_parse_delimited_list(.type_parameter, modifiers)!
	p.expect(.relational)!
	if params.len == 0 {
		return p.error_at(p.start, 'Type parameter list cannot be empty.')
	}
	p.set_list(node, .params, params)
	return p.finish_node(node, 'TSTypeParameterDeclaration')
}

// ts_try_parse_type_parameters is tsTryParseTypeParameters (-1: there are none).
fn (mut p Parser) ts_try_parse_type_parameters(modifiers ParameterModifiers) !int {
	return if p.ts_match_left_relational() { p.ts_parse_type_parameters(modifiers)! } else { -1 }
}

fn (mut p Parser) ts_parse_type_arguments(in_expression bool) !int {
	node := p.start_node()
	old_in_type := p.in_type
	old_context := p.context.clone()
	p.in_type = true
	p.context = [old_context[0]]
	p.expect(.relational)!
	params := p.ts_parse_delimited_list(.type_argument, .no_modifiers)!
	p.context = old_context
	p.in_type = old_in_type
	if params.len == 0 {
		return p.error_at(p.start, 'Type argument list cannot be empty.')
	}
	if in_expression {
		p.re_scan_lt_gt()
	}
	if !p.ts_match_right_relational() {
		return p.unexpected()
	}
	p.expr_allowed = false
	p.next(false)!
	p.set_list(node, .params, params)
	return p.finish_node(node, 'TSTypeParameterInstantiation')
}

// ts_parse_type_arguments_in_expression is tsParseTypeArgumentsInExpression (-1: undefined).
fn (mut p Parser) ts_parse_type_arguments_in_expression() !int {
	if p.re_scan_lt() != .relational {
		return -1
	}
	return p.ts_parse_type_arguments(true)!
}

// ListItem is what a tsParseDelimitedList is a list of.
enum ListItem as u8 {
	enum_member
	heritage
	tuple_element
	type_parameter
	type_argument
}

fn (p &Parser) ts_is_list_terminator(kind ListItem) bool {
	return match kind {
		.enum_member { p.typ == .brace_r }
		.heritage { p.typ == .brace_l }
		.tuple_element { p.typ == .bracket_r }
		.type_parameter, .type_argument { p.ts_match_right_relational() }
	}
}

fn (mut p Parser) ts_parse_delimited_list(kind ListItem, modifiers ParameterModifiers) ![]int {
	mut result := []int{}
	for !p.ts_is_list_terminator(kind) {
		element := match kind {
			.enum_member { p.ts_parse_enum_member()! }
			.heritage { p.ts_parse_heritage()! }
			.tuple_element { p.ts_parse_tuple_element_type()! }
			.type_parameter { p.ts_parse_type_parameter(modifiers)! }
			.type_argument { p.ts_parse_type()! }
		}
		result << element
		if p.eat(.comma)! {
			continue
		}
		if p.ts_is_list_terminator(kind) {
			break
		}
		// tsParseDelimitedListWorker expects a comma here, which it has just not found.
		return p.unexpected()
	}
	return result
}

// ---------------------------------------------------------------------------------------------
// Types.

fn (mut p Parser) ts_parse_entity_name(allow_reserved_words bool) !int {
	mut entity := p.parse_ident(allow_reserved_words)!
	for p.eat(.dot)! {
		node := p.start_node_at(p.start_of(entity))
		p.set_node(node, .left, entity)
		p.set_node(node, .right, p.parse_ident(allow_reserved_words)!)
		entity = p.finish_node(node, 'TSQualifiedName')
	}
	return entity
}

fn (mut p Parser) ts_eat_then_parse_type(token TT) !int {
	return if p.typ == token { p.ts_next_then_parse_type()! } else { -1 }
}

fn (mut p Parser) ts_expect_then_parse_type(token TT) !int {
	if p.typ != token {
		return p.unexpected()
	}
	return p.ts_next_then_parse_type()!
}

fn (mut p Parser) ts_next_then_parse_type() !int {
	old_in_type := p.in_type
	p.in_type = true
	p.next(false)!
	typ := p.ts_parse_type()!
	p.in_type = old_in_type
	return typ
}

// ts_parse_type_annotation is tsParseTypeAnnotation().
fn (mut p Parser) ts_parse_type_annotation() !int {
	node := p.start_node()
	return p.ts_parse_type_annotation_of(node, true)!
}

fn (mut p Parser) ts_parse_type_annotation_of(node int, eat_colon bool) !int {
	old_in_type := p.in_type
	p.in_type = true
	if eat_colon {
		p.expect(.colon)!
	}
	p.set_node(node, .type_annotation, p.ts_parse_type()!)
	p.in_type = old_in_type
	return p.finish_node(node, 'TSTypeAnnotation')
}

fn (mut p Parser) ts_try_parse_type_annotation() !int {
	return if p.typ == .colon { p.ts_parse_type_annotation()! } else { -1 }
}

// ts_skip_parameter_start takes any exception for `false`.
fn (mut p Parser) ts_skip_parameter_start() !bool {
	if token_is_identifier(p.typ) || p.typ == .k_this {
		p.next(false)!
		return true
	}
	if p.typ == .brace_l {
		p.parse_obj(true, mut p.no_refs) or { return false }
		return true
	}
	if p.typ == .bracket_l {
		p.next(false)!
		p.parse_binding_list(.bracket_r, true, true, false) or { return false }
		return true
	}
	return false
}

fn (mut p Parser) ts_is_unambiguously_start_of_function_type() !bool {
	p.next(false)!
	if p.typ == .paren_r || p.typ == .ellipsis {
		return true
	}
	if p.ts_skip_parameter_start()! {
		if p.typ in [.colon, .comma, .question, .eq] {
			return true
		}
		if p.typ == .paren_r {
			p.next(false)!
			return p.typ == .arrow
		}
	}
	return false
}

fn (mut p Parser) ts_is_start_of_function_type() !bool {
	if p.ts_match_left_relational() {
		return true
	}
	if p.typ != .paren_l {
		return false
	}
	state := p.checkpoint()
	result := p.ts_is_unambiguously_start_of_function_type()!
	p.restore(state)
	return result
}

fn (mut p Parser) ts_is_start_of_mapped_type() !bool {
	state := p.checkpoint()
	result := p.ts_mapped_type_follows()!
	p.restore(state)
	return result
}

fn (mut p Parser) ts_mapped_type_follows() !bool {
	p.next(false)!
	if p.eat(.plus_min)! {
		return p.is_ts_word(.ts_readonly)
	}
	if p.is_ts_word(.ts_readonly) {
		p.next(false)!
	}
	if p.typ != .bracket_l {
		return false
	}
	p.next(false)!
	if !token_is_identifier(p.typ) {
		return false
	}
	p.next(false)!
	return p.typ == .k_in
}

fn (mut p Parser) ts_parse_binding_list_for_signature() ![]int {
	patterns := p.parse_binding_list(.paren_r, true, true, false)!
	for pattern in patterns {
		if pattern < 0 {
			return cannot_read('type')
		}
		typ := p.type_of(pattern)
		if typ !in ['Identifier', 'RestElement', 'ObjectPattern', 'ArrayPattern'] {
			return p.error_at(p.start_of(pattern), 'Name in a signature must be an Identifier, ObjectPattern or ArrayPattern, instead got ${typ}.')
		}
	}
	return patterns
}

// ts_parse_asserts is tsTryParse(tsParseTypePredicateAsserts).
fn (mut p Parser) ts_parse_asserts() !bool {
	if p.typ != .ts_asserts {
		return false
	}
	state := p.checkpoint()
	contains_esc := p.contains_esc
	p.next(false)!
	if !token_is_identifier(p.typ) && p.typ != .k_this {
		p.restore(state)
		return false
	}
	if contains_esc {
		return p.error_at(p.last_tok_start, 'Escape sequence in keyword asserts')
	}
	return true
}

fn (mut p Parser) ts_parse_this_type_or_this_type_predicate() !int {
	this := p.start_node()
	p.next(false)!
	p.finish_node(this, 'TSThisType')
	if !p.is_contextual('is') || p.line_break_before() {
		return this
	}
	p.next(false)!
	node := p.start_node_at(p.start_of(this))
	p.set_node(node, .parameter_name, this)
	annotation := p.start_node()
	p.set_node(node, .type_annotation, p.ts_parse_type_annotation_of(annotation, false)!)
	p.set_flag(node, .asserts, false)
	return p.finish_node(node, 'TSTypePredicate')
}

// ts_parse_type_predicate_prefix is tsTryParse(tsParseTypePredicatePrefix): the name before an `is`.
fn (mut p Parser) ts_parse_type_predicate_prefix() !int {
	state := p.checkpoint()
	id := p.parse_ident(false)!
	if p.is_contextual('is') && !p.line_break_before() {
		p.next(false)!
		return id
	}
	p.restore(state)
	return -1
}

fn (mut p Parser) ts_parse_type_or_type_predicate_annotation(return_token TT) !int {
	old_in_type := p.in_type
	p.in_type = true
	t := p.start_node()
	p.expect(return_token)!
	p.ts_parse_type_or_type_predicate(t)!
	p.in_type = old_in_type
	return p.finish_node(t, 'TSTypeAnnotation')
}

fn (mut p Parser) ts_parse_type_or_type_predicate(t int) ! {
	node := p.start_node()
	mut variable := if token_is_identifier(p.typ) {
		p.ts_parse_type_predicate_prefix()!
	} else {
		-1
	}
	mut asserts := false
	if variable < 0 {
		asserts = p.ts_parse_asserts()!
		if asserts && p.typ == .k_this {
			mut predicate := p.ts_parse_this_type_or_this_type_predicate()!
			if p.type_of(predicate) == 'TSThisType' {
				p.set_node(node, .parameter_name, predicate)
				p.set_flag(node, .asserts, true)
				p.set_null(node, .type_annotation)
				predicate = p.finish_node(node, 'TSTypePredicate')
			} else {
				p.nodes[predicate].start = p.start_of(node)
				p.set_flag(predicate, .asserts, true)
			}
			p.set_node(t, .type_annotation, predicate)
			return
		}
		if !asserts {
			p.ts_parse_type_annotation_of(t, false)!
			return
		}
		if token_is_identifier(p.typ) {
			variable = p.ts_parse_type_predicate_prefix()!
		}
		if variable < 0 {
			p.set_node(node, .parameter_name, p.parse_ident(false)!)
			p.set_flag(node, .asserts, asserts)
			p.set_null(node, .type_annotation)
			p.set_node(t, .type_annotation, p.finish_node(node, 'TSTypePredicate'))
			return
		}
	}
	annotation := p.start_node()
	p.set_node(node, .parameter_name, variable)
	p.set_node(node, .type_annotation, p.ts_parse_type_annotation_of(annotation, false)!)
	p.set_flag(node, .asserts, asserts)
	p.set_node(t, .type_annotation, p.finish_node(node, 'TSTypePredicate'))
}

fn (mut p Parser) ts_fill_signature(return_token TT, signature int) ! {
	type_parameters := p.ts_try_parse_type_parameters(.no_modifiers)!
	if type_parameters >= 0 {
		p.set_node(signature, .type_parameters, type_parameters)
	}
	p.expect(.paren_l)!
	p.set_list(signature, .parameters, p.ts_parse_binding_list_for_signature()!)
	if return_token == .arrow || p.typ == return_token {
		p.set_node(signature, .type_annotation, p.ts_parse_type_or_type_predicate_annotation(return_token)!)
	}
}

// ts_try_next_parse_constant_context: the `const` of `as const` (-1: none).
fn (mut p Parser) ts_try_next_parse_constant_context() !int {
	ahead := p.lookahead(1)!
	if ahead.typ != .k_const {
		return -1
	}
	p.next(false)!
	reference := p.ts_parse_type_reference()!
	if p.has(reference, .type_arguments) {
		return p.error_at(p.start_of(p.get(reference, .type_name)), "Cannot find name 'const'.")
	}
	return reference
}

fn (mut p Parser) ts_parse_function_type() !int {
	node := p.start_node()
	old := p.in_disallow_conditional
	p.in_disallow_conditional = false
	p.ts_fill_signature(.arrow, node)!
	p.in_disallow_conditional = old
	return p.finish_node(node, 'TSFunctionType')
}

fn (mut p Parser) ts_parse_constructor_type(abstract_ bool) !int {
	node := p.start_node()
	p.set_flag(node, .abstract_, abstract_)
	if abstract_ {
		p.next(false)!
	}
	p.next(false)!
	old := p.in_disallow_conditional
	p.in_disallow_conditional = false
	p.ts_fill_signature(.arrow, node)!
	p.in_disallow_conditional = old
	return p.finish_node(node, 'TSConstructorType')
}

fn (mut p Parser) ts_parse_union_type_or_higher() !int {
	node := p.start_node()
	leading := p.eat(.bitwise_or)!
	mut types := []int{}
	for {
		types << p.ts_parse_intersection_type_or_higher()!
		if !p.eat(.bitwise_or)! {
			break
		}
	}
	if types.len == 1 && !leading {
		return types[0]
	}
	p.set_list(node, .types, types)
	return p.finish_node(node, 'TSUnionType')
}

fn (mut p Parser) ts_parse_intersection_type_or_higher() !int {
	node := p.start_node()
	leading := p.eat(.bitwise_and)!
	mut types := []int{}
	for {
		types << p.ts_parse_type_operator_or_higher()!
		if !p.eat(.bitwise_and)! {
			break
		}
	}
	if types.len == 1 && !leading {
		return types[0]
	}
	p.set_list(node, .types, types)
	return p.finish_node(node, 'TSIntersectionType')
}

fn (mut p Parser) ts_parse_type_operator_or_higher() !int {
	if token_is_ts_type_operator(p.typ) && !p.contains_esc {
		node := p.start_node()
		operator := p.value.s
		p.next(false)!
		p.set_str(node, .operator, operator)
		typ := p.ts_parse_type_operator_or_higher()!
		p.set_node(node, .type_annotation, typ)
		if operator == 'readonly' && p.type_of(typ) !in ['TSTupleType', 'TSArrayType'] {
			return p.error_at(p.start_of(node), "'readonly' type modifier is only permitted on array and tuple literal types.")
		}
		return p.finish_node(node, 'TSTypeOperator')
	}
	if p.is_contextual('infer') {
		return p.ts_parse_infer_type()!
	}
	old := p.in_disallow_conditional
	p.in_disallow_conditional = false
	typ := p.ts_parse_array_type_or_higher()!
	p.in_disallow_conditional = old
	return typ
}

fn (mut p Parser) ts_parse_infer_type() !int {
	node := p.start_node()
	p.next(false)!
	parameter := p.start_node()
	p.ts_parse_type_parameter_name(parameter)!
	// tsTryParse(tsParseConstraintForInferType)
	if p.typ == .k_extends {
		state := p.checkpoint()
		p.next(false)!
		old := p.in_disallow_conditional
		p.in_disallow_conditional = true
		constraint := p.ts_parse_type()!
		p.in_disallow_conditional = old
		if old || p.typ != .question {
			p.set_node(parameter, .constraint, constraint)
		} else {
			p.restore(state)
		}
	}
	p.set_node(node, .type_parameter, p.finish_node(parameter, 'TSTypeParameter'))
	return p.finish_node(node, 'TSInferType')
}

fn (mut p Parser) ts_parse_import_type() !int {
	node := p.start_node()
	p.expect(.k_import)!
	p.expect(.paren_l)!
	if p.typ != .string_ {
		return p.error_at(p.start, 'Argument in a type import must be a string literal.')
	}
	p.set_node(node, .argument, p.parse_expr_atom(mut p.no_refs, .no, false)!)
	p.expect(.paren_r)!
	if p.eat(.dot)! {
		p.set_node(node, .qualifier, p.ts_parse_entity_name(true)!)
	}
	if p.ts_match_left_relational() {
		p.set_node(node, .type_arguments, p.ts_parse_type_arguments(false)!)
	}
	return p.finish_node(node, 'TSImportType')
}

fn (mut p Parser) ts_parse_type_query() !int {
	node := p.start_node()
	p.expect(.k_typeof)!
	name := if p.typ == .k_import {
		p.ts_parse_import_type()!
	} else {
		p.ts_parse_entity_name(true)!
	}
	p.set_node(node, .expr_name, name)
	if !p.line_break_before() && p.ts_match_left_relational() {
		p.set_node(node, .type_arguments, p.ts_parse_type_arguments(false)!)
	}
	return p.finish_node(node, 'TSTypeQuery')
}

fn (mut p Parser) ts_parse_mapped_type() !int {
	node := p.start_node()
	p.expect(.brace_l)!
	if p.typ == .plus_min {
		p.set_str(node, .readonly, p.value.s)
		p.next(false)!
		p.expect_contextual('readonly')!
	} else if p.eat_contextual('readonly')! {
		p.set_flag(node, .readonly, true)
	}
	p.expect(.bracket_l)!
	parameter := p.start_node()
	p.ts_parse_type_parameter_name(parameter)!
	p.set_node(parameter, .constraint, p.ts_expect_then_parse_type(.k_in)!)
	p.set_node(node, .type_parameter, p.finish_node(parameter, 'TSTypeParameter'))
	if p.eat_contextual('as')! {
		p.set_node(node, .name_type, p.ts_parse_type()!)
	}
	p.expect(.bracket_r)!
	if p.typ == .plus_min {
		p.set_str(node, .optional, p.value.s)
		p.next(false)!
		p.expect(.question)!
	} else if p.eat(.question)! {
		p.set_flag(node, .optional, true)
	}
	annotation := p.ts_eat_then_parse_type(.colon)!
	if annotation >= 0 {
		p.set_node(node, .type_annotation, annotation)
	}
	p.semicolon()!
	p.expect(.brace_r)!
	return p.finish_node(node, 'TSMappedType')
}

fn (mut p Parser) ts_is_tuple_element_label() !bool {
	if !token_is_keyword_or_identifier(p.typ) {
		return false
	}
	next := p.lookahead(1)!
	if next.typ == .colon {
		return true
	}
	if next.typ != .question {
		return false
	}
	after := p.lookahead(2)!
	return after.typ == .colon
}

fn (mut p Parser) ts_parse_tuple_element_type() !int {
	start := p.start
	rest := p.eat(.ellipsis)!
	mut typ := -1
	if p.ts_is_tuple_element_label()! {
		labeled := p.start_node()
		p.set_node(labeled, .label, p.parse_ident(true)!)
		p.set_flag(labeled, .optional, p.eat(.question)!)
		p.expect(.colon)!
		p.set_node(labeled, .element_type, p.ts_parse_type()!)
		typ = p.finish_node(labeled, 'TSNamedTupleMember')
	} else {
		typ = p.ts_parse_type()!
		optional := p.eat(.question)!
		if p.eat(.colon)! {
			return p.error_at(p.start_of(typ), 'Tuple members must be labeled with a simple identifier.')
		}
		if optional {
			node := p.start_node_at(p.start_of(typ))
			p.set_node(node, .type_annotation, typ)
			typ = p.finish_node(node, 'TSOptionalType')
		}
	}
	if rest {
		node := p.start_node_at(start)
		p.set_node(node, .type_annotation, typ)
		typ = p.finish_node(node, 'TSRestType')
	}
	return typ
}

fn (mut p Parser) ts_parse_tuple_type() !int {
	node := p.start_node()
	p.expect(.bracket_l)!
	elements := p.ts_parse_delimited_list(.tuple_element, .no_modifiers)!
	p.expect(.bracket_r)!
	mut seen_optional := false
	for element in elements {
		typ := p.type_of(element)
		optional := typ == 'TSOptionalType' || (typ == 'TSNamedTupleMember'
			&& p.flag(element, .optional))
		if seen_optional && typ != 'TSRestType' && !optional {
			return p.error_at(p.start_of(element), 'A required element cannot follow an optional element.')
		}
		seen_optional = seen_optional || optional
	}
	p.set_list(node, .element_types, elements)
	return p.finish_node(node, 'TSTupleType')
}

fn (mut p Parser) ts_parse_type_reference() !int {
	node := p.start_node()
	p.set_node(node, .type_name, p.ts_parse_entity_name(true)!)
	if !p.line_break_before() && p.ts_match_left_relational() {
		p.set_node(node, .type_arguments, p.ts_parse_type_arguments(false)!)
	}
	return p.finish_node(node, 'TSTypeReference')
}

fn keyword_type_from_name(value string) string {
	return match value {
		'any' { 'TSAnyKeyword' }
		'boolean' { 'TSBooleanKeyword' }
		'bigint' { 'TSBigIntKeyword' }
		'never' { 'TSNeverKeyword' }
		'number' { 'TSNumberKeyword' }
		'object' { 'TSObjectKeyword' }
		'string' { 'TSStringKeyword' }
		'symbol' { 'TSSymbolKeyword' }
		'undefined' { 'TSUndefinedKeyword' }
		'unknown' { 'TSUnknownKeyword' }
		'void' { 'TSVoidKeyword' }
		'null' { 'TSNullKeyword' }
		else { '' }
	}
}

fn (mut p Parser) ts_parse_non_array_type() !int {
	match p.typ {
		.string_, .num, .k_true, .k_false {
			node := p.start_node()
			p.set_node(node, .literal, p.parse_expr_atom(mut p.no_refs, .no, false)!)
			return p.finish_node(node, 'TSLiteralType')
		}
		.plus_min {
			if p.value.s == '-' {
				node := p.start_node()
				ahead := p.lookahead(1)!
				if ahead.typ != .num {
					return p.unexpected()
				}
				p.set_node(node, .literal, p.parse_maybe_unary(mut p.no_refs, false, false, .no)!)
				return p.finish_node(node, 'TSLiteralType')
			}
			return p.unexpected()
		}
		.k_this {
			return p.ts_parse_this_type_or_this_type_predicate()!
		}
		.k_typeof {
			return p.ts_parse_type_query()!
		}
		.k_import {
			return p.ts_parse_import_type()!
		}
		.brace_l {
			if p.ts_is_start_of_mapped_type()! {
				return p.ts_parse_mapped_type()!
			}
			node := p.start_node()
			p.set_list(node, .members, p.ts_parse_object_type_members()!)
			return p.finish_node(node, 'TSTypeLiteral')
		}
		.bracket_l {
			return p.ts_parse_tuple_type()!
		}
		.paren_l {
			node := p.start_node()
			p.next(false)!
			p.set_node(node, .type_annotation, p.ts_parse_type()!)
			p.expect(.paren_r)!
			return p.finish_node(node, 'TSParenthesizedType')
		}
		.back_quote, .dollar_brace_l {
			node := p.start_node()
			p.set_node(node, .literal, p.parse_template(false)!)
			return p.finish_node(node, 'TSLiteralType')
		}
		else {}
	}
	if !token_is_keyword_or_identifier(p.typ) {
		return p.unexpected()
	}
	keyword := keyword_type_from_name(p.value.s)
	if keyword != '' && p.lookahead_char_code() != int(`.`) {
		node := p.start_node()
		p.next(false)!
		return p.finish_node(node, keyword)
	}
	return p.ts_parse_type_reference()!
}

fn (mut p Parser) ts_parse_array_type_or_higher() !int {
	mut typ := p.ts_parse_non_array_type()!
	for !p.line_break_before() && p.typ == .bracket_l {
		p.next(false)!
		node := p.start_node_at(p.start_of(typ))
		if p.typ == .bracket_r {
			p.set_node(node, .element_type, typ)
			p.next(false)!
			typ = p.finish_node(node, 'TSArrayType')
		} else {
			p.set_node(node, .object_type, typ)
			p.set_node(node, .index_type, p.ts_parse_type()!)
			p.expect(.bracket_r)!
			typ = p.finish_node(node, 'TSIndexedAccessType')
		}
	}
	return typ
}

fn (mut p Parser) ts_parse_non_conditional_type() !int {
	if p.ts_is_start_of_function_type()! {
		return p.ts_parse_function_type()!
	}
	if p.typ == .k_new {
		return p.ts_parse_constructor_type(false)!
	}
	if p.is_ts_word(.ts_abstract) {
		ahead := p.lookahead(1)!
		if ahead.typ == .k_new {
			return p.ts_parse_constructor_type(true)!
		}
	}
	return p.ts_parse_union_type_or_higher()!
}

fn (mut p Parser) ts_parse_type() !int {
	if !p.in_type {
		return Crash{
			message: 'Assert fail'
		}
	}
	typ := p.ts_parse_non_conditional_type()!
	if p.in_disallow_conditional || p.line_break_before() || p.typ != .k_extends {
		return typ
	}
	p.next(false)!
	node := p.start_node_at(p.start_of(typ))
	p.set_node(node, .check_type, typ)
	old := p.in_disallow_conditional
	p.in_disallow_conditional = true
	p.set_node(node, .extends_type, p.ts_parse_non_conditional_type()!)
	p.in_disallow_conditional = old
	p.expect(.question)!
	p.in_disallow_conditional = false
	p.set_node(node, .true_type, p.ts_parse_type()!)
	p.in_disallow_conditional = old
	p.expect(.colon)!
	p.in_disallow_conditional = false
	p.set_node(node, .false_type, p.ts_parse_type()!)
	p.in_disallow_conditional = old
	return p.finish_node(node, 'TSConditionalType')
}

// ---------------------------------------------------------------------------------------------
// The members of an interface and of a type literal.

// ts_try_parse_index_signature is tsTryParseIndexSignature (false: it is not one).
fn (mut p Parser) ts_try_parse_index_signature(node int) !bool {
	if p.typ != .bracket_l {
		return false
	}
	state := p.checkpoint()
	p.next(false)!
	mut is_signature := token_is_identifier(p.typ)
	if is_signature {
		p.next(false)!
		is_signature = p.typ == .colon
	}
	p.restore(state)
	if !is_signature {
		return false
	}
	p.expect(.bracket_l)!
	id := p.parse_ident(false)!
	p.set_node(id, .type_annotation, p.ts_parse_type_annotation()!)
	p.nodes[id].end = p.last_tok_end
	p.expect(.bracket_r)!
	p.set_list(node, .parameters, [id])
	annotation := p.ts_try_parse_type_annotation()!
	if annotation >= 0 {
		p.set_node(node, .type_annotation, annotation)
	}
	p.ts_parse_type_member_semicolon()!
	p.finish_node(node, 'TSIndexSignature')
	return true
}

fn (mut p Parser) ts_parse_type_member_semicolon() ! {
	if !p.eat(.comma)! && !p.is_line_terminator()! {
		p.expect(.semi)!
	}
}

fn (mut p Parser) ts_parse_signature_member(typ string, node int) !int {
	p.ts_fill_signature(.colon, node)!
	p.ts_parse_type_member_semicolon()!
	return p.finish_node(node, typ)
}

fn (mut p Parser) ts_parse_property_or_method_signature(node int, readonly bool) !int {
	if p.eat(.question)! {
		p.set_flag(node, .optional, true)
	}
	if p.typ != .paren_l && !p.ts_match_left_relational() {
		if readonly {
			p.set_flag(node, .readonly, true)
		}
		annotation := p.ts_try_parse_type_annotation()!
		if annotation >= 0 {
			p.set_node(node, .type_annotation, annotation)
		}
		p.ts_parse_type_member_semicolon()!
		return p.finish_node(node, 'TSPropertySignature')
	}
	if readonly {
		return p.error_at(p.start_of(node), "'readonly' modifier can only appear on a property declaration or index signature.")
	}
	kind := p.text(node, .kind)
	if kind != '' && p.ts_match_left_relational() {
		return p.error_at(p.start, 'An accessor cannot have type parameters.')
	}
	p.ts_fill_signature(.colon, node)!
	p.ts_parse_type_member_semicolon()!
	params := p.list(node, .parameters)
	if kind == 'get' {
		if params.len > 0 {
			return p.error_at(p.start, "A 'get' accesor must not have any formal parameters.")
		}
	} else if kind == 'set' {
		if params.len != 1 {
			return p.error_at(p.start, "A 'get' accesor must not have any formal parameters.")
		}
		first := params[0]
		if p.is_this_param(first) {
			return p.error_at(p.start, "'get' and 'set' accessors cannot declare 'this' parameters.")
		}
		if p.type_of(first) == 'Identifier' && p.flag(first, .optional) {
			return p.error_at(p.start, "A 'set' accessor cannot have an optional parameter.")
		}
		if p.type_of(first) == 'RestElement' {
			return p.error_at(p.start, "A 'set' accessor cannot have rest parameter.")
		}
		annotation := p.get(node, .type_annotation)
		if annotation >= 0 {
			return p.error_at(p.start_of(annotation), "A 'set' accessor cannot have a return type annotation.")
		}
	} else {
		p.set_str(node, .kind, 'method')
	}
	return p.finish_node(node, 'TSMethodSignature')
}

fn (mut p Parser) ts_parse_type_member() !int {
	node := p.start_node()
	if p.typ == .paren_l || p.ts_match_left_relational() {
		return p.ts_parse_signature_member('TSCallSignatureDeclaration', node)!
	}
	if p.typ == .k_new {
		id := p.start_node()
		p.next(false)!
		if p.typ == .paren_l || p.ts_match_left_relational() {
			return p.ts_parse_signature_member('TSConstructSignatureDeclaration', node)!
		}
		p.set_str(id, .name, 'new')
		p.set_node(node, .key, p.finish_node(id, 'Identifier'))
		return p.ts_parse_property_or_method_signature(node, false)!
	}
	m := p.ts_parse_modifiers(['readonly'], ['declare', 'abstract', 'private', 'protected', 'public',
		'static', 'override'], false, modifier_on_type_member)!
	p.set_modifiers(node, m)
	if p.ts_try_parse_index_signature(node)! {
		return node
	}
	p.parse_property_name(node)!
	key := p.get(node, .key)
	if !p.flag(node, .computed) && p.type_of(key) == 'Identifier' && p.name_of(key) in [
		'get',
		'set',
	]
		&& p.ts_token_can_follow_modifier() {
		p.set_str(node, .kind, p.name_of(key))
		p.parse_property_name(node)!
	}
	return p.ts_parse_property_or_method_signature(node, p.flag(node, .readonly))!
}

fn (mut p Parser) ts_parse_type_members() ![]int {
	mut members := []int{}
	for p.typ != .brace_r {
		members << p.ts_parse_type_member()!
	}
	return members
}

fn (mut p Parser) ts_parse_object_type_members() ![]int {
	p.expect(.brace_l)!
	members := p.ts_parse_type_members()!
	p.expect(.brace_r)!
	return members
}
