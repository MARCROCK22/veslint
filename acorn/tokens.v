module acorn

// The token types of acorn 8.19.2 (tokentype.js) and @sveltejs/acorn-typescript 1.0.13
// (tokenType.ts), and acorn's contexts (tokencontext.js).

enum TT as u8 {
	num
	regexp
	string_
	name
	private_id
	eof
	bracket_l
	bracket_r
	brace_l
	brace_r
	paren_l
	paren_r
	comma
	semi
	colon
	dot
	question
	question_dot
	arrow
	template
	invalid_template
	ellipsis
	back_quote
	dollar_brace_l
	eq
	assign
	inc_dec
	prefix
	logical_or
	logical_and
	bitwise_or
	bitwise_xor
	bitwise_and
	equality
	relational
	bit_shift
	plus_min
	modulo
	star
	slash
	starstar
	coalesce
	// keywords, from k_break to k_delete
	k_break
	k_case
	k_catch
	k_continue
	k_debugger
	k_default
	k_do
	k_else
	k_finally
	k_for
	k_function
	k_if
	k_return
	k_switch
	k_throw
	k_try
	k_var
	k_const
	k_while
	k_with
	k_new
	k_this
	k_super
	k_class
	k_extends
	k_export
	k_import
	k_null
	k_true
	k_false
	k_in
	k_instanceof
	k_typeof
	k_void
	k_delete
	// TypeScript's words, from ts_assert to ts_type
	ts_assert
	ts_asserts
	ts_global
	ts_keyof
	ts_readonly
	ts_unique
	ts_abstract
	ts_declare
	ts_enum
	ts_module
	ts_namespace
	ts_interface
	ts_type
	at
}

// TokenInfo is what acorn's TokenType says of a type (binop 0: none).
struct TokenInfo {
	keyword     string
	before_expr bool
	starts_expr bool
	is_loop     bool
	is_assign   bool
	prefix      bool
	postfix     bool
	binop       int
}

const token_infos = build_token_infos()

fn build_token_infos() []TokenInfo {
	mut t := []TokenInfo{len: int(TT.at) + 1}
	before := TokenInfo{
		before_expr: true
	}
	starts := TokenInfo{
		starts_expr: true
	}
	both := TokenInfo{
		before_expr: true
		starts_expr: true
	}
	for k in [TT.num, .regexp, .string_, .name, .private_id, .back_quote] {
		t[int(k)] = starts
	}
	for k in [TT.bracket_l, .brace_l, .paren_l, .dollar_brace_l] {
		t[int(k)] = both
	}
	for k in [TT.comma, .semi, .colon, .question, .arrow, .ellipsis, .starstar] {
		t[int(k)] = before
	}
	for k in [TT.eq, .assign] {
		t[int(k)] = TokenInfo{
			before_expr: true
			is_assign:   true
		}
	}
	t[int(TT.inc_dec)] = TokenInfo{
		prefix:      true
		postfix:     true
		starts_expr: true
	}
	t[int(TT.prefix)] = TokenInfo{
		before_expr: true
		prefix:      true
		starts_expr: true
	}
	binops := {
		TT.logical_or:  1
		TT.logical_and: 2
		TT.bitwise_or:  3
		TT.bitwise_xor: 4
		TT.bitwise_and: 5
		TT.equality:    6
		TT.relational:  7
		TT.bit_shift:   8
		TT.modulo:      10
		TT.star:        10
		TT.slash:       10
		TT.coalesce:    1
	}
	for k, prec in binops {
		t[int(k)] = TokenInfo{
			before_expr: true
			binop:       prec
		}
	}
	t[int(TT.plus_min)] = TokenInfo{
		before_expr: true
		binop:       9
		prefix:      true
		starts_expr: true
	}
	for word, k in keyword_types {
		t[int(k)] = TokenInfo{
			keyword:     word
			before_expr: word in ['case', 'default', 'do', 'else', 'return', 'throw', 'new', 'extends',
				'in', 'instanceof', 'typeof', 'void', 'delete']
			starts_expr: word in ['function', 'new', 'this', 'super', 'class', 'import', 'null',
				'true', 'false', 'typeof', 'void', 'delete']
			is_loop:     word in ['do', 'for', 'while']
			prefix:      word in ['typeof', 'void', 'delete']
			binop:       if word in ['in', 'instanceof'] { 7 } else { 0 }
		}
	}
	for k in int(TT.ts_assert) .. int(TT.ts_type) + 1 {
		t[k] = starts
	}
	return t
}

const keyword_types = {
	'break':      TT.k_break
	'case':       TT.k_case
	'catch':      TT.k_catch
	'continue':   TT.k_continue
	'debugger':   TT.k_debugger
	'default':    TT.k_default
	'do':         TT.k_do
	'else':       TT.k_else
	'finally':    TT.k_finally
	'for':        TT.k_for
	'function':   TT.k_function
	'if':         TT.k_if
	'return':     TT.k_return
	'switch':     TT.k_switch
	'throw':      TT.k_throw
	'try':        TT.k_try
	'var':        TT.k_var
	'const':      TT.k_const
	'while':      TT.k_while
	'with':       TT.k_with
	'new':        TT.k_new
	'this':       TT.k_this
	'super':      TT.k_super
	'class':      TT.k_class
	'extends':    TT.k_extends
	'export':     TT.k_export
	'import':     TT.k_import
	'null':       TT.k_null
	'true':       TT.k_true
	'false':      TT.k_false
	'in':         TT.k_in
	'instanceof': TT.k_instanceof
	'typeof':     TT.k_typeof
	'void':       TT.k_void
	'delete':     TT.k_delete
}

// ts_word_types are the words acorn-typescript gives a token type of their own.
const ts_word_types = {
	'assert':    TT.ts_assert
	'asserts':   TT.ts_asserts
	'global':    TT.ts_global
	'keyof':     TT.ts_keyof
	'readonly':  TT.ts_readonly
	'unique':    TT.ts_unique
	'abstract':  TT.ts_abstract
	'declare':   TT.ts_declare
	'enum':      TT.ts_enum
	'module':    TT.ts_module
	'namespace': TT.ts_namespace
	'interface': TT.ts_interface
	'type':      TT.ts_type
}

@[inline]
fn (t TT) info() TokenInfo {
	return token_infos[int(t)]
}

@[inline]
fn (t TT) is_keyword() bool {
	return int(t) >= int(TT.k_break) && int(t) <= int(TT.k_delete)
}

fn (t TT) keyword() string {
	return if t.is_keyword() { token_infos[int(t)].keyword } else { '' }
}

@[inline]
fn (t TT) is_ts_word() bool {
	return int(t) >= int(TT.ts_assert) && int(t) <= int(TT.ts_type)
}

// token_is_identifier: a name, or one of TypeScript's words.
@[inline]
fn token_is_identifier(t TT) bool {
	return t == .name || t.is_ts_word()
}

@[inline]
fn token_is_keyword_or_identifier(t TT) bool {
	return t == .name || t.is_keyword() || t.is_ts_word()
}

fn token_is_literal_property_name(t TT) bool {
	return t in [.name, .string_, .num] || t.is_keyword() || t.is_ts_word()
}

fn token_is_ts_declaration_start(t TT) bool {
	return t in [.ts_abstract, .ts_declare, .ts_enum, .ts_module, .ts_namespace, .ts_interface,
		.ts_type]
}

fn token_is_ts_type_operator(t TT) bool {
	return t in [.ts_keyof, .ts_readonly, .ts_unique]
}

// Ctx is a TokContext.
enum Ctx as u8 {
	b_stat
	b_expr
	b_tmpl
	p_stat
	p_expr
	q_tmpl
	f_stat
	f_expr
	f_expr_gen
	f_gen
}

fn (c Ctx) is_expr() bool {
	return c in [.b_expr, .p_expr, .q_tmpl, .f_expr, .f_expr_gen]
}

fn (c Ctx) is_function() bool {
	return c in [.f_stat, .f_expr, .f_expr_gen, .f_gen]
}

fn (c Ctx) is_generator() bool {
	return c in [.f_expr_gen, .f_gen]
}
