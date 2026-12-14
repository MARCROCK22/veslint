module react_compiler

// Port of CompilerError.ts: the diagnostics the compiler raises, the error type that carries them, and
// the text the rules of eslint-plugin-react-hooks report (printErrorMessage with `eslint: true`).

// ErrorCategory says which rule of the plugin reports a diagnostic (see lint_rules).
pub enum ErrorCategory {
	hooks
	capitalized_calls
	static_components
	use_memo
	void_use_memo
	preserve_manual_memo
	memo_dependencies
	incompatible_library
	immutability
	globals
	refs
	effect_dependencies
	effect_exhaustive_dependencies
	effect_set_state
	effect_derivations_of_state
	error_boundaries
	purity
	render_set_state
	invariant
	todo
	syntax
	unsupported_syntax
	config
	gating
	suppression
	fbt
}

pub enum ErrorSeverity {
	error
	warning
	hint
	off
}

pub enum LintRulePreset {
	recommended
	recommended_latest
	off
}

// LintRule is what getRuleForCategory gives: the rule of the plugin that reports a category.
pub struct LintRule {
pub:
	category ErrorCategory
	// category_name is the name of the category upstream (`RenderSetState`).
	category_name string
	severity      ErrorSeverity
	name          string
	preset        LintRulePreset
}

// lint_rules has one rule per category, in the order of the enum: the order of the plugin's rules.
pub const lint_rules = [
	LintRule{.hooks, 'Hooks', .error, 'hooks', .off},
	LintRule{.capitalized_calls, 'CapitalizedCalls', .error, 'capitalized-calls', .off},
	LintRule{.static_components, 'StaticComponents', .error, 'static-components', .recommended},
	LintRule{.use_memo, 'UseMemo', .error, 'use-memo', .recommended},
	LintRule{.void_use_memo, 'VoidUseMemo', .error, 'void-use-memo', .recommended_latest},
	LintRule{.preserve_manual_memo, 'PreserveManualMemo', .error, 'preserve-manual-memoization', .recommended},
	LintRule{.memo_dependencies, 'MemoDependencies', .error, 'memo-dependencies', .off},
	LintRule{.incompatible_library, 'IncompatibleLibrary', .warning, 'incompatible-library', .recommended},
	LintRule{.immutability, 'Immutability', .error, 'immutability', .recommended},
	LintRule{.globals, 'Globals', .error, 'globals', .recommended},
	LintRule{.refs, 'Refs', .error, 'refs', .recommended},
	LintRule{.effect_dependencies, 'EffectDependencies', .error, 'memoized-effect-dependencies', .off},
	LintRule{.effect_exhaustive_dependencies, 'EffectExhaustiveDependencies', .error, 'exhaustive-effect-dependencies', .off},
	LintRule{.effect_set_state, 'EffectSetState', .error, 'set-state-in-effect', .recommended},
	LintRule{.effect_derivations_of_state, 'EffectDerivationsOfState', .error, 'no-deriving-state-in-effects', .off},
	LintRule{.error_boundaries, 'ErrorBoundaries', .error, 'error-boundaries', .recommended},
	LintRule{.purity, 'Purity', .error, 'purity', .recommended},
	LintRule{.render_set_state, 'RenderSetState', .error, 'set-state-in-render', .recommended},
	LintRule{.invariant, 'Invariant', .error, 'invariant', .off},
	LintRule{.todo, 'Todo', .hint, 'todo', .off},
	LintRule{.syntax, 'Syntax', .error, 'syntax', .off},
	LintRule{.unsupported_syntax, 'UnsupportedSyntax', .warning, 'unsupported-syntax', .recommended},
	LintRule{.config, 'Config', .error, 'config', .recommended},
	LintRule{.gating, 'Gating', .error, 'gating', .recommended},
	LintRule{.suppression, 'Suppression', .error, 'rule-suppression', .off},
	LintRule{.fbt, 'FBT', .error, 'fbt', .off},
]

// text is the name of the category upstream.
pub fn (c ErrorCategory) text() string {
	return lint_rules[int(c)].category_name
}

// severity is the severity of the rule of the category.
pub fn (c ErrorCategory) severity() ErrorSeverity {
	return lint_rules[int(c)].severity
}

fn (c ErrorCategory) heading() string {
	return match c {
		.effect_dependencies, .incompatible_library, .preserve_manual_memo, .unsupported_syntax {
			'Compilation Skipped'
		}
		.invariant { 'Invariant' }
		.todo { 'Todo' }
		else { 'Error' }
	}
}

pub enum SuggestionOp {
	insert_before
	insert_after
	remove
	replace
}

// Suggestion is a CompilerSuggestion; `start` and `end` are byte offsets.
pub struct Suggestion {
pub:
	op          SuggestionOp
	start       int
	end         int
	description string
	text        string
}

// DiagnosticDetail is a CompilerDiagnosticDetail: the source of an error (`is_hint` false), or a hint.
pub struct DiagnosticDetail {
pub:
	is_hint bool
	loc     SourceLocation
	message string
}

// Diagnostic is both a CompilerDiagnostic and the older CompilerErrorDetail (`legacy`), which has one
// location (`loc`) instead of details and prints another message.
@[heap]
pub struct Diagnostic {
pub:
	category        ErrorCategory
	reason          string
	description     string
	has_description bool
	legacy          bool
	loc             SourceLocation
pub mut:
	details     []DiagnosticDetail
	suggestions []Suggestion
	// after is the name of the last pass logged when the error was raised; only the comparison with the
	// oracle reads it.
	after string
}

// DiagnosticOptions are the arguments of new_diagnostic and new_error_detail. An empty description
// is none, unless has_description.
@[params]
pub struct DiagnosticOptions {
pub:
	category        ErrorCategory
	reason          string
	description     string
	has_description bool
	loc             SourceLocation // new_error_detail only
	suggestions     []Suggestion
}

// new_diagnostic is CompilerDiagnostic.create; add the details with `with`.
pub fn new_diagnostic(o DiagnosticOptions) &Diagnostic {
	return &Diagnostic{
		category:        o.category
		reason:          o.reason
		description:     o.description
		has_description: o.has_description || o.description != ''
		suggestions:     o.suggestions
	}
}

// new_error_detail is `new CompilerErrorDetail(options)`.
pub fn new_error_detail(o DiagnosticOptions) &Diagnostic {
	return &Diagnostic{
		category:        o.category
		reason:          o.reason
		description:     o.description
		has_description: o.has_description || o.description != ''
		suggestions:     o.suggestions
		loc:             o.loc
		legacy:          true
	}
}

// with adds an `error` detail (withDetails) and returns the diagnostic.
pub fn (d &Diagnostic) with(loc SourceLocation, message string) &Diagnostic {
	mut m := unsafe { d }
	m.details << DiagnosticDetail{
		loc:     loc
		message: message
	}
	return d
}

// with_hint adds a `hint` detail and returns the diagnostic.
pub fn (d &Diagnostic) with_hint(message string) &Diagnostic {
	mut m := unsafe { d }
	m.details << DiagnosticDetail{
		is_hint: true
		message: message
	}
	return d
}

// primary_location is where the rule reports the diagnostic; generated when it is not reported.
pub fn (d &Diagnostic) primary_location() SourceLocation {
	if d.legacy {
		return d.loc
	}
	for detail in d.details {
		if !detail.is_hint {
			return detail.loc
		}
	}
	return generated_source
}

// message is printErrorMessage(source, {eslint: true}). `filename` is ESLint's name of the file; the
// locations that hermes-parser gives have none (parsed_by_hermes).
pub fn (d &Diagnostic) message(lines []string, filename string) string {
	mut out := '${d.category.heading()}: ${d.reason}'
	if d.has_description {
		out += '\n\n${d.description}.'
	}
	if d.legacy {
		if !d.loc.is_generated() {
			out += location_heading(filename, d.loc)
			out += print_code_frame(lines, d.loc, d.reason) + '\n\n'
		}
		return out
	}
	for detail in d.details {
		if detail.is_hint {
			out += '\n\n${detail.message}'
			continue
		}
		if detail.loc.is_generated() {
			continue
		}
		out += location_heading(filename, detail.loc)
		out += print_code_frame(lines, detail.loc, detail.message)
	}
	return out
}

fn location_heading(filename string, loc SourceLocation) string {
	if parsed_by_hermes(filename) {
		return '\n\n'
	}
	return '\n\n${filename}:${loc.start_line}:${loc.start_column + 1}\n'
}

// str is toString() of the diagnostic.
pub fn (d &Diagnostic) str() string {
	mut out := '${d.category.heading()}: ${d.reason}'
	if d.has_description {
		out += '. ${d.description}.'
	}
	loc := d.primary_location()
	if !loc.is_generated() {
		out += ' (${loc.start_line}:${loc.start_column})'
	}
	return out
}

// CompilerError is what a pass throws: a V error with diagnostics.
pub struct CompilerError {
	Error
pub:
	details []&Diagnostic
}

pub fn (e CompilerError) msg() string {
	return e.details.map(it.str()).join('\n\n')
}

fn throw_detail(d &Diagnostic) IError {
	return IError(CompilerError{
		details: [d]
	})
}

// invariant_error is the error of `CompilerError.invariant(false, …)`: `return invariant_error(…)`.
pub fn invariant_error(reason string, description string, loc SourceLocation) IError {
	return throw_detail(new_diagnostic(
		category:    .invariant
		reason:      reason
		description: description
	).with(loc, reason))
}

// invariant_error_message is invariant_error with a `message` of its own.
pub fn invariant_error_message(reason string, description string, message string, loc SourceLocation) IError {
	return throw_detail(new_diagnostic(
		category:    .invariant
		reason:      reason
		description: description
	).with(loc, message))
}

// todo_error is the error of `CompilerError.throwTodo`.
pub fn todo_error(reason string, description string, loc SourceLocation) IError {
	return throw_detail(new_error_detail(
		category:    .todo
		reason:      reason
		description: description
		loc:         loc
	))
}

// config_error is the error of `CompilerError.throwInvalidConfig`.
pub fn config_error(reason string, description string, loc SourceLocation) IError {
	return throw_detail(new_error_detail(
		category:    .config
		reason:      reason
		description: description
		loc:         loc
	))
}
