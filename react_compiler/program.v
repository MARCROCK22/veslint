module react_compiler

import estree
import strings

// Port of Program.ts and of RunReactCompiler.ts: which functions of a file are compiled, in which
// order, and the events that come out.

pub enum EventKind {
	compile_error
	compile_success
	compile_skip
	compile_unexpected_throw
	pipeline_error // an exception that is not a diagnostic
}

// Event is an event of the compiler's logger. The rules only report compile_error.
pub struct Event {
pub:
	kind   EventKind
	detail &Diagnostic = unsafe { nil } // compile_error
	loc    SourceLocation // the others: of the function, or of the directive that skips it
	name   string         // compile_success: the name of the function
	reason string         // compile_skip
}

// Program is what is compiled: a file that Babel can parse.
pub struct Program {
pub:
	file     &Node // babel_file's
	source   string
	filename string // ESLint's
	options  Options
	comments []Comment // in order; read only when the options look for suppressions
}

// new_program makes the Program of a file from its ESTree. An error: Babel does not parse the file, and
// so no rule reports anything.
pub fn new_program(t &estree.EsTree, source string, filename string, options Options, comments []Comment) !Program {
	file := babel_file(t, parsed_by_hermes(filename))!
	crawl(file)!
	return Program{
		file:     file
		source:   source
		filename: filename
		options:  options
		comments: comments
	}
}

// Result is what run gives: the events, and with options.trace the text of the oracle.
pub struct Result {
pub:
	events  []Event
	dump    string
	skipped string // why the plugin's parser rejects the file; '' when it does not
}

// ProgramContext is what the functions of a file share.
@[heap]
pub struct ProgramContext {
pub:
	options  Options
	filename string
	source   string
mut:
	suppressions         []SuppressionRange
	has_module_opt_out   bool
	events               []Event
	default_shapes       &ShapeRegistry  = unsafe { nil }
	next_anonymous_shape int             = first_anonymous_shape
	dump                 strings.Builder = strings.new_builder(0)
	compiled             int
	// logged_errors is how many errors of the current function the dump has.
	logged_errors int
	lines         []string
}

struct FunctionToCompile {
	func    &Node
	fn_type ReactFunctionType
}

// run compiles the functions of a file as the rules of the plugin do. The tree is modified: names that
// shadow others are renamed.
pub fn run(p Program) Result {
	mut ctx := &ProgramContext{
		options:  p.options
		filename: p.filename
		source:   p.source
	}
	ctx.compile_program(unsafe { p.file.get(.program) }, p.comments) or {
		// Upstream's transform stops at an error of the configuration.
	}
	if ctx.options.trace {
		ctx.dump_events()
	}
	return Result{
		events: ctx.events
		dump:   ctx.dump.str()
	}
}

fn (mut c ProgramContext) log_error(d &Diagnostic, after string) {
	if d.after == '' {
		mut m := unsafe { d }
		m.after = after
	}
	c.events << Event{
		kind:   .compile_error
		detail: d
	}
}

// handle_error is handleError: the error is logged, and thrown again if the options say so.
fn (mut c ProgramContext) handle_error(err IError, after string, loc SourceLocation) ! {
	c.log_errors(err, after, loc)
	panics := match c.options.panic_threshold {
		.all_errors { true }
		.critical_errors {
			err !is CompilerError || (err as CompilerError).details.any(it.category.severity() == .error)
		}
		.none_ { false }
	}
	if panics || (err is CompilerError && err.details.any(it.category == .config)) {
		return err
	}
}

// log_errors is logError. `loc` is the function's.
fn (mut c ProgramContext) log_errors(err IError, after string, loc SourceLocation) {
	if err is CompilerError {
		for d in err.details {
			c.log_error(d, after)
		}
	} else {
		c.events << Event{
			kind:   .pipeline_error
			loc:    loc
			reason: err.msg()
		}
	}
}

fn (mut c ProgramContext) compile_program(program &Node, comments []Comment) ! {
	if c.should_skip(program) {
		return
	}
	restricted := restricted_imports(program, c.options.environment.validate_blocklisted_imports)
	if restricted.len > 0 {
		c.handle_error(CompilerError{
			details: restricted
		}, 'start', generated_source)!
		return
	}
	env := &c.options.environment
	rules := if env.validate_exhaustive_memoization_dependencies && env.validate_hooks_usage {
		[]string{}
	} else if c.options.has_eslint_suppression {
		c.options.eslint_suppression_rules
	} else {
		['react-hooks/exhaustive-deps', 'react-hooks/rules-of-hooks']
	}
	c.suppressions = find_program_suppressions(comments, rules, c.options.flow_suppressions)
	c.has_module_opt_out = !isnil(unsafe { c.opt_out_directive(program.list(.directives)) })
	for item in c.functions_to_compile(program)! {
		c.process_function(item)!
	}
}

fn (c &ProgramContext) should_skip(program &Node) bool {
	if c.options.has_sources {
		if !c.options.sources.any(c.filename.contains(it)) {
			return true
		}
	} else if c.filename.contains('node_modules') {
		return true
	}
	runtime := if c.options.target == '19' {
		'react/compiler-runtime'
	} else {
		'react-compiler-runtime'
	}
	for statement in program.list(.body) {
		if statement.typ != .import_declaration || unsafe { statement.get(.source).str } != runtime {
			continue
		}
		for s in statement.list(.specifiers) {
			if s.typ != .import_specifier {
				continue
			}
			imported := unsafe { s.get(.imported) }
			if imported.name == 'c' || imported.str == 'c' {
				return true
			}
		}
	}
	return false
}

fn restricted_imports(program &Node, restricted []string) []&Diagnostic {
	mut errors := []&Diagnostic{}
	for statement in program.list(.body) {
		if statement.typ == .import_declaration && unsafe { statement.get(.source).str } in restricted {
			errors << new_error_detail(
				category:    .todo
				reason:      'Bailing out due to blocklisted import'
				description: 'Import from module ${unsafe { statement.get(.source).str }}'
				loc:         statement.loc
			)
		}
	}
	return errors
}

@[unsafe]
fn (c &ProgramContext) opt_out_directive(directives []&Node) &Node {
	names := if c.options.has_custom_opt_out {
		c.options.custom_opt_out_directives
	} else {
		['use no forget', 'use no memo']
	}
	for d in directives {
		if d.get(.value).str in names {
			return d
		}
	}
	return unsafe { nil }
}

// opt_in_directive is tryFindDirectiveEnablingMemoization; nil when there is none.
@[unsafe]
fn (c &ProgramContext) opt_in_directive(directives []&Node) !&Node {
	for d in directives {
		if d.get(.value).str in ['use forget', 'use memo'] {
			return d
		}
	}
	if !c.options.dynamic_gating {
		return unsafe { nil }
	}
	mut found := []&Node{}
	mut errors := []&Diagnostic{}
	for d in directives {
		text := d.get(.value).str
		if !text.starts_with('use memo if(') || !text.ends_with(')') {
			continue
		}
		name := text['use memo if('.len..text.len - 1]
		if name.contains(')') {
			continue
		}
		if is_valid_identifier(name) {
			found << d
		} else {
			errors << new_error_detail(
				category:    .gating
				reason:      'Dynamic gating directive is not a valid JavaScript identifier'
				description: "Found '${text}'"
				loc:         d.loc
			)
		}
	}
	if errors.len > 0 {
		return CompilerError{
			details: errors
		}
	}
	if found.len > 1 {
		return throw_detail(new_error_detail(
			category:    .gating
			reason:      'Multiple dynamic gating directives found'
			description: 'Expected a single directive but found [${found.map(it.get(.value).str).join(', ')}]'
			loc:         found[0].loc
		))
	}
	return if found.len == 1 { found[0] } else { unsafe { &Node(nil) } }
}

fn (c &ProgramContext) functions_to_compile(program &Node) ![]FunctionToCompile {
	mut queue := []FunctionToCompile{}
	c.find_functions(program, mut queue)!
	return queue
}

fn (c &ProgramContext) find_functions(node &Node, mut queue []FunctionToCompile) ! {
	match node.typ {
		.class_declaration, .class_expression {
			return
		}
		.function_declaration, .function_expression, .arrow_function_expression {
			if c.options.compilation_mode != .all || unsafe { node.scope.parent().block.typ } == .program {
				if fn_type := c.react_function_type(node) {
					queue << FunctionToCompile{node, fn_type}
					return
				}
				if c.options.compilation_mode == .unknown {
					return error('Unexpected compilationMode')
				}
			}
		}
		else {}
	}
	for p in node.props {
		if p.is_list {
			for item in p.list {
				if !isnil(item) {
					c.find_functions(item, mut queue)!
				}
			}
		} else if !isnil(p.node) {
			c.find_functions(p.node, mut queue)!
		}
	}
}

fn (c &ProgramContext) react_function_type(func &Node) ?ReactFunctionType {
	body := unsafe { func.get(.body) }
	if body.typ == .block_statement {
		opt_in := unsafe { c.opt_in_directive(body.list(.directives)) or { &Node(nil) } }
		if !isnil(opt_in) {
			return component_or_hook_like(func) or { ReactFunctionType.other }
		}
	}
	return match c.options.compilation_mode {
		.annotation, .syntax, .unknown { none }
		.infer { component_or_hook_like(func) }
		.all { component_or_hook_like(func) or { ReactFunctionType.other } }
	}
}

fn is_hook(path &Node) bool {
	if path.typ == .identifier {
		return is_hook_name(path.name)
	}
	if path.typ == .member_expression && !path.computed && is_hook(unsafe { path.get(.property) }) {
		object := unsafe { path.get(.object) }
		return object.typ == .identifier && is_component_name(object.name)
	}
	return false
}

// is_component_name is /^[A-Z]/.
pub fn is_component_name(name string) bool {
	return name.len > 0 && name[0] >= `A` && name[0] <= `Z`
}

fn is_react_api(node &Node, name string) bool {
	return node.is_identifier(name) || (node.typ == .member_expression
		&& unsafe { node.get(.object).is_identifier('React') } && unsafe { node.get(.property).is_identifier(name) })
}

// is_callback_of: the function is an argument (or the callee) of a call of that function of React.
fn is_callback_of(func &Node, name string) bool {
	return func.parent.typ == .call_expression && is_react_api(unsafe { func.parent.get(.callee) }, name)
}

fn is_valid_component_params(params []&Node) bool {
	if params.len == 0 {
		return true
	}
	if params.len > 2 {
		return false
	}
	annotation := unsafe { params[0].get(.type_annotation) }
	if !isnil(annotation) && annotation.typ == .ts_type_annotation {
		if unsafe { annotation.get(.type_annotation).typ } in [.ts_array_type, .ts_big_int_keyword,
			.ts_boolean_keyword, .ts_constructor_type, .ts_function_type, .ts_literal_type,
			.ts_never_keyword, .ts_number_keyword, .ts_string_keyword, .ts_symbol_keyword,
			.ts_tuple_type] {
			return false
		}
	}
	if params.len == 1 {
		return params[0].typ != .rest_element
	}
	return params[1].typ == .identifier
		&& (params[1].name.contains('ref') || params[1].name.contains('Ref'))
}

// component_or_hook_like is getComponentOrHookLike.
fn component_or_hook_like(func &Node) ?ReactFunctionType {
	name := unsafe { function_name(func) }
	if !isnil(name) && name.typ == .identifier && is_component_name(name.name) {
		if calls_hooks_or_creates_jsx(func) && is_valid_component_params(func.list(.params))
			&& !returns_non_node(func) {
			return .component
		}
		return none
	}
	if !isnil(name) && is_hook(name) {
		return if calls_hooks_or_creates_jsx(func) { ReactFunctionType.hook } else { none }
	}
	if func.typ != .function_declaration
		&& (is_callback_of(func, 'forwardRef') || is_callback_of(func, 'memo')) {
		return if calls_hooks_or_creates_jsx(func) { ReactFunctionType.component } else { none }
	}
	return none
}

// function_name is getFunctionName: the function's, or the one of the variable it is the value of. (The
// other cases upstream means to have never match: it compares a NodePath with a string.)
@[unsafe]
fn function_name(func &Node) &Node {
	if func.typ == .function_declaration {
		return func.get(.id)
	}
	if func.parent.typ == .variable_declarator && func.key == .init {
		id := func.parent.get(.id)
		if id.typ in [.identifier, .member_expression] {
			return id
		}
	}
	return unsafe { nil }
}

fn is_nested_function(node &Node) bool {
	return node.typ in [.arrow_function_expression, .function_expression, .function_declaration]
}

fn calls_hooks_or_creates_jsx(func &Node) bool {
	for p in func.props {
		if p.is_list {
			for item in p.list {
				if !isnil(item) && calls_hooks_in(item) {
					return true
				}
			}
		} else if !isnil(p.node) && calls_hooks_in(p.node) {
			return true
		}
	}
	return false
}

fn calls_hooks_in(node &Node) bool {
	if is_nested_function(node) {
		return false
	}
	if int(node.typ) >= int(NodeType.jsx_attribute) && int(node.typ) <= int(NodeType.jsx_closing_fragment) {
		return true
	}
	if node.typ == .call_expression && is_hook(unsafe { node.get(.callee) }) {
		return true
	}
	return calls_hooks_or_creates_jsx(node)
}

fn is_non_node(node &Node) bool {
	return isnil(node) || node.typ in [.object_expression, .arrow_function_expression,
		.function_expression, .big_int_literal, .class_expression, .new_expression]
}

// returns_non_node is returnsNonNode: what the last `return` of the function gives is no node of React.
fn returns_non_node(func &Node) bool {
	mut result := false
	if func.typ == .arrow_function_expression && unsafe { func.get(.body).typ } != .block_statement {
		result = is_non_node(unsafe { func.get(.body) })
	}
	return last_return_is_non_node(func, result)
}

fn last_return_is_non_node(node &Node, before bool) bool {
	mut result := before
	for p in node.props {
		items := if p.is_list { p.list } else { [p.node] }
		for item in items {
			if isnil(item) || is_nested_function(item) || item.typ == .object_method {
				continue
			}
			if item.typ == .return_statement {
				result = is_non_node(unsafe { item.get(.argument) })
			}
			result = last_return_is_non_node(item, result)
		}
	}
	return result
}

fn (mut c ProgramContext) process_function(item FunctionToCompile) ! {
	func := item.func
	body := unsafe { func.get(.body) }
	mut opt_out := unsafe { &Node(nil) }
	if body.typ == .block_statement {
		unsafe {
			c.opt_in_directive(body.list(.directives)) or {
				c.handle_error(err, 'start', func.loc)!
				return
			}
		}
		opt_out = unsafe { c.opt_out_directive(body.list(.directives)) }
	}
	suppressions := suppressions_of(c.suppressions, func)
	if suppressions.len > 0 {
		c.fail_function(CompilerError{
			details: suppressions_error(suppressions)
		}, 'start', func.loc, opt_out)!
		return
	}
	mut env := c.new_environment(item)
	name := env.compile() or {
		e := err
		if e is CompilerError && e.details.all(it.category != .invariant) {
			c.events << Event{
				kind: .compile_unexpected_throw
				loc:  func.loc
			}
		}
		c.fail_function(e, env.last_pass, func.loc, opt_out)!
		return
	}
	if env.errors.len > 0 {
		c.fail_function(CompilerError{
			details: env.errors
		}, env.last_pass, func.loc, opt_out)!
		return
	}
	if !c.options.ignore_use_no_forget && !isnil(opt_out) {
		c.events << Event{
			kind:   .compile_skip
			loc:    opt_out.loc
			// Upstream prints the node of the directive, not its text.
			reason: "Skipped due to '[object Object]' directive."
		}
		return
	}
	c.events << Event{
		kind: .compile_success
		loc:  func.loc
		name: name
	}
}

// fail_function logs the errors of a function. One with a directive that opts out never stops the rest.
fn (mut c ProgramContext) fail_function(err IError, after string, loc SourceLocation, opt_out &Node) ! {
	if isnil(opt_out) {
		c.handle_error(err, after, loc)!
	} else {
		c.log_errors(err, after, loc)
	}
}
