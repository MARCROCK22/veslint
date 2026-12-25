module rules

import estree
import json2
import time

// Port of the `one-var` rule of ESLint 10.17.0.

const ovar_messages = {
	'combineUninitialized': "Combine this with the previous '{{type}}' statement with uninitialized variables."
	'combineInitialized':   "Combine this with the previous '{{type}}' statement with initialized variables."
	'splitUninitialized':   "Split uninitialized '{{type}}' declarations into multiple statements."
	'splitInitialized':     "Split initialized '{{type}}' declarations into multiple statements."
	'splitRequires':        'Split requires to be separated into a single block.'
	'combine':              "Combine this with the previous '{{type}}' statement."
	'split':                "Split '{{type}}' declarations into multiple statements."
}

// The kinds of VariableDeclaration, and their names in the options.
const ovar_kinds = ['var', 'let', 'const', 'using', 'await using']
const ovar_option_names = ['var', 'let', 'const', 'using', 'awaitUsing']

// OvarMode is "always", "never" or "consecutive" for the variables of a kind, '' without it.
struct OvarMode {
mut:
	initialized   string
	uninitialized string
}

struct OvarOptions {
mut:
	separate_requires bool
	modes             []OvarMode // by kind, as in ovar_kinds
}

fn ovar_options(options []json2.Any) !OvarOptions {
	modes := ['always', 'never', 'consecutive']
	given := if options.len > 0 { options[0] } else { json2.Any('always') }
	mut out := OvarOptions{
		modes: []OvarMode{len: ovar_kinds.len}
	}
	if given is string {
		if given !in modes {
			return error('the option of `${one_var}` must be "always", "never", "consecutive" or an object')
		}
		for mut mode in out.modes {
			mode.initialized = given
			mode.uninitialized = given
		}
		return out
	}
	mut known := ['separateRequires', 'initialized', 'uninitialized']
	known << ovar_option_names
	o := option_object(one_var, options, known)!
	out.separate_requires = o.bool_value('separateRequires')!
	for key, value in o.values {
		if key != 'separateRequires' && (value !is string || value.str() !in modes) {
			return error('option `${key}` of `${one_var}` must be "always", "never" or "consecutive"')
		}
	}
	for i, name in ovar_option_names {
		mode := unnames_text(o, name, '')!
		out.modes[i].initialized = unnames_text(o, 'initialized', mode)!
		out.modes[i].uninitialized = unnames_text(o, 'uninitialized', mode)!
	}
	return out
}

// OvarSeen says which variables of a kind a function or a block has already.
struct OvarSeen {
mut:
	initialized   bool
	uninitialized bool
	required      bool
}

// OvarCounts are the declarators of a declaration.
struct OvarCounts {
	total         int
	initialized   int
	uninitialized int
	requires      int // the ones of initialized that are a `require(…)`
}

fn ovar_count(t &estree.EsTree, declarators []int) OvarCounts {
	mut initialized := 0
	mut requires := 0
	for declarator in declarators {
		init := cna_child(t, declarator, .init)
		if init < 0 {
			continue
		}
		initialized++
		if t.typ(init) == .call_expression
			&& unnames_name(t, cna_child(t, init, .callee)) == 'require' {
			requires++
		}
	}
	return OvarCounts{
		total:         declarators.len
		initialized:   initialized
		uninitialized: declarators.len - initialized
		requires:      requires
	}
}

struct OvarCtx {
	file CnaFile
	o    OvarOptions
mut:
	functions []OvarSeen   // what each function around has of `var`
	blocks    [][]OvarSeen // what each block around has of each kind
	findings  []Finding
}

// has_only_one ports hasOnlyOneStatement: the declaration is the first one of its kind, and is remembered.
fn (mut x OvarCtx) has_only_one(kind int, counts OvarCounts) bool {
	mode := x.o.modes[kind]
	always_initialized := mode.initialized == 'always'
	always_uninitialized := mode.uninitialized == 'always'
	mut seen := if kind == 0 { x.functions.last() } else { x.blocks.last()[kind] }
	if counts.requires == 0 && always_initialized && always_uninitialized
		&& (seen.initialized || seen.uninitialized) {
		return false
	}
	if counts.uninitialized > 0 && always_uninitialized && seen.uninitialized {
		return false
	}
	if counts.initialized > 0 && always_initialized && seen.initialized && counts.requires == 0 {
		return false
	}
	if seen.required && counts.requires > 0 {
		return false
	}
	// recordTypes
	if always_uninitialized && counts.uninitialized > 0 {
		seen.uninitialized = true
	}
	if always_initialized {
		required := if x.o.separate_requires { counts.requires } else { 0 }
		if required > 0 {
			seen.required = true
		}
		if counts.initialized > required {
			seen.initialized = true
		}
	}
	if kind == 0 {
		x.functions[x.functions.len - 1] = seen
	} else {
		x.blocks[x.blocks.len - 1][kind] = seen
	}
	return true
}

// report adds a problem of the declaration, with what its fixer yields.
fn (mut x OvarCtx) report(c &Checker, node int, message_id string, fixes []Fix) ! {
	has_fix, fix := merge_fixes_in(x.file.src, fixes)!
	x.findings << Finding{
		stmt:       c.es_tree_position(x.file.t, node)
		message_id: message_id
		data:       {
			'type': x.file.t.string_of(node, .kind) or { '' }
		}
		has_fix:    has_fix
		fix:        fix
	}
}

// text is the text of a token.
@[inline]
fn (x &OvarCtx) text(token SourceToken) string {
	return x.file.src[token.start..token.end]
}

// join ports joinDeclarations: the declaration goes on with the one before it.
fn (x &OvarCtx) join(node int) []Fix {
	t := x.file.t
	siblings := cna_body(t, cna_parent(t, node))
	mut index := 0
	for index < siblings.len && t.nodes[siblings[index]].start != t.nodes[node].start {
		index++
	}
	if index == 0 || index >= siblings.len || !ovar_same_kind(t, siblings[index - 1], node) {
		return []Fix{}
	}
	start := t.nodes[node].start
	first := x.file.tokens.after(start, false) or { return []Fix{} }
	before := x.file.tokens.before(start, false) or { return []Fix{} }
	mut fixes := []Fix{}
	if x.text(before) == ';' {
		fixes << fix_replace_range(before.start, before.end, ',')
	} else {
		fixes << fix_insert_at(before.end, ',')
	}
	// `await using` and `declare let` start with two keywords.
	if cna_flag(t, node, .declare_) || (t.string_of(node, .kind) or { '' }) == 'await using' {
		second := x.file.tokens.after(first.end, false) or { return []Fix{} }
		fixes << fix_remove_range(second.start, second.end)
	}
	fixes << fix_remove_range(first.start, first.end)
	return fixes
}

// ovar_same_kind: both are declarations of the same kind, with `declare` or without it.
fn ovar_same_kind(t &estree.EsTree, a int, b int) bool {
	return t.typ(a) == .variable_declaration
		&& (t.string_of(a, .kind) or { '' }) == (t.string_of(b, .kind) or { '' })
		&& cna_flag(t, a, .declare_) == cna_flag(t, b, .declare_)
}

// split ports splitDeclarations: a declaration for each declarator.
fn (x &OvarCtx) split(c &Checker, node int, declarators []int) []Fix {
	t := x.file.t
	parent := cna_parent(t, node)
	is_exported := cna_is(t, parent, .export_named_declaration)
	list := if is_exported { cna_parent(t, parent) } else { parent }
	if list < 0 || t.typ(list) !in [.program, .block_statement, .static_block, .switch_case] {
		return []Fix{}
	}
	mut head := t.string_of(node, .kind) or { '' }
	if cna_flag(t, node, .declare_) {
		head = 'declare ${head}'
	}
	if is_exported {
		head = 'export ${head}'
	}
	tokens := x.file.tokens
	mut fixes := []Fix{}
	for declarator in declarators {
		comma := tokens.after(t.nodes[declarator].end, false) or { continue }
		if x.text(comma) != ',' {
			continue
		}
		next := tokens.after(comma.end, true) or { continue }
		if next.start == comma.end {
			// `var x,y`
			fixes << fix_replace_range(comma.start, comma.end, '; ${head} ')
		} else if next.is_comment() || c.cna_line(t, next.start) > c.cna_line(t, comma.end) {
			// The name is in another line, or after comments: they stay where they are.
			name := tokens.after(comma.end, false) or { continue }
			fixes << fix_replace_range(comma.start, name.start, ';${x.file.src[comma.end..name.start]}${head} ')
		} else {
			fixes << fix_replace_range(comma.start, comma.end, '; ${head}')
		}
	}
	return fixes
}

// check ports checkVariableDeclaration.
fn (mut x OvarCtx) check(c &Checker, node int) ! {
	t := x.file.t
	kind := ovar_kinds.index(t.string_of(node, .kind) or { '' })
	if kind < 0 {
		return
	}
	mode := x.o.modes[kind]
	parent := cna_parent(t, node)
	declarators := t.list(node, .declarations) or { []int{} }
	counts := ovar_count(t, declarators)
	if mode.initialized == 'always' && x.o.separate_requires && counts.requires > 0
		&& counts.requires < counts.total {
		x.report(c, node, 'splitRequires', []Fix{})!
	}
	// consecutive
	siblings := cna_body(t, parent)
	index := siblings.index(node)
	if index > 0 && ovar_same_kind(t, siblings[index - 1], node) {
		before := ovar_count(t, t.list(siblings[index - 1], .declarations) or { []int{} })
		requires := counts.requires + before.requires
		if requires == 0 || requires == counts.total + before.total {
			initialized := mode.initialized == 'consecutive'
			uninitialized := mode.uninitialized == 'consecutive'
			if initialized && uninitialized {
				x.report(c, node, 'combine', x.join(node))!
			} else if initialized && counts.initialized > 0 && before.initialized > 0 {
				x.report(c, node, 'combineInitialized', x.join(node))!
			} else if uninitialized && counts.uninitialized > 0 && before.uninitialized > 0 {
				x.report(c, node, 'combineUninitialized', x.join(node))!
			}
		}
	}
	// always
	if !x.has_only_one(kind, counts) {
		if mode.initialized == 'always' && mode.uninitialized == 'always' {
			x.report(c, node, 'combine', x.join(node))!
		} else {
			if mode.initialized == 'always' && counts.initialized > 0 {
				x.report(c, node, 'combineInitialized', x.join(node))!
			}
			if mode.uninitialized == 'always' && counts.uninitialized > 0 {
				if t.typ(parent) in [.for_in_statement, .for_of_statement]
					&& cna_has(t, parent, .left, node) {
					return
				}
				x.report(c, node, 'combineUninitialized', x.join(node))!
			}
		}
	}
	// never
	if counts.total < 2 || (cna_is(t, parent, .for_statement) && cna_has(t, parent, .init, node)) {
		return
	}
	if mode.initialized == 'never' && mode.uninitialized == 'never' {
		x.report(c, node, 'split', x.split(c, node, declarators))!
	} else if mode.initialized == 'never' && counts.initialized > 0 {
		x.report(c, node, 'splitInitialized', x.split(c, node, declarators))!
	} else if mode.uninitialized == 'never' && counts.uninitialized > 0 {
		x.report(c, node, 'splitUninitialized', x.split(c, node, declarators))!
	}
}

fn (mut c Checker) lint_one_var(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	o := ovar_options(c.rule_options(one_var))!
	file := c.cna_file(root, abs_path) or { return []Finding{} }
	mut x := OvarCtx{
		file:      file
		o:         o
		functions: [OvarSeen{}]
		blocks:    [[]OvarSeen{len: ovar_kinds.len}]
	}
	for step in file.steps {
		match file.t.typ(step.node) {
			.function_declaration, .function_expression, .arrow_function_expression, .static_block {
				if step.leave {
					x.functions.pop()
					x.blocks.pop()
				} else {
					x.functions << OvarSeen{}
					x.blocks << []OvarSeen{len: ovar_kinds.len}
				}
			}
			.block_statement, .for_statement, .for_in_statement, .for_of_statement,
			.switch_statement {
				if step.leave {
					x.blocks.pop()
				} else {
					x.blocks << []OvarSeen{len: ovar_kinds.len}
				}
			}
			.variable_declaration {
				if !step.leave {
					stats.checked++
					x.check(c, step.node)!
				}
			}
			else {}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return x.findings
}
