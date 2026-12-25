module react_compiler

import jsregexp

// Port of Environment.ts: what the passes share while they compile one function: the counters of ids,
// the types of the globals and of the modules, the configuration and the errors recorded so far.

// Environment is made once per compiled function; the functions nested in it share it.
@[heap]
pub struct Environment {
pub:
	fn_type ReactFunctionType
	config  &EnvironmentConfig
	// parent_function is the outermost function being compiled.
	parent_function &Node
pub mut:
	program_context    &ProgramContext
	outlined_functions []OutlinedFunction
	// errors are the diagnostics recorded with record_error, in order.
	errors []&Diagnostic
	// last_pass is the name of the last pass logged (Diagnostic.after).
	last_pass           string // the last pass of log_hir or log_reactive
	passes              map[string]int
	next_identifier     int
	next_block          int
	next_scope          int
	next_type           int
	shapes              &ShapeRegistry
	module_types        map[string]&Type // nil: a module without types
	context_identifiers map[voidptr]bool // the Identifiers (nodes) of the bindings captured and reassigned
	hoisted_identifiers map[voidptr]bool
	// lowering_depth is how many expressions are being lowered, one inside the other.
	lowering_depth int
}

pub struct OutlinedFunction {
pub:
	func     &HIRFunction
	has_type bool
	fn_type  ReactFunctionType
}

pub fn (mut e Environment) next_identifier_id() int {
	e.next_identifier++
	return e.next_identifier - 1
}

pub fn (mut e Environment) next_block_id() int {
	e.next_block++
	return e.next_block - 1
}

pub fn (mut e Environment) next_scope_id() int {
	e.next_scope++
	return e.next_scope - 1
}

// make_type is makeType(): a new unknown.
pub fn (mut e Environment) make_type() &Type {
	e.next_type++
	return &Type{
		id: e.next_type - 1
	}
}

// record_error is env.recordError: the compilation goes on and the error is reported at its end. An
// invariant is thrown: `env.record_error(d)!`.
pub fn (mut e Environment) record_error(d &Diagnostic) ! {
	if d.category == .invariant {
		return throw_detail(d)
	}
	if d.after == '' {
		mut m := unsafe { d }
		m.after = e.last_pass
	}
	e.errors << d
}

// record_errors records the diagnostics of an error.
pub fn (mut e Environment) record_errors(errors []&Diagnostic) ! {
	for d in errors {
		e.record_error(d)!
	}
}

// log_errors is env.logErrors: the diagnostics are reported as they are, and the function still compiles.
pub fn (mut e Environment) log_errors(errors []&Diagnostic) {
	for d in errors {
		e.program_context.log_error(d, e.last_pass)
	}
}

// has_errors is env.hasErrors().
pub fn (e &Environment) has_errors() bool {
	return e.errors.len > 0
}

pub fn (e &Environment) is_context_identifier(node &Node) bool {
	return voidptr(node) in e.context_identifiers
}

pub fn (e &Environment) is_hoisted_identifier(node &Node) bool {
	return voidptr(node) in e.hoisted_identifiers
}

pub fn (mut e Environment) add_hoisted_identifier(node &Node) {
	e.context_identifiers[voidptr(node)] = true
	e.hoisted_identifiers[voidptr(node)] = true
}

// generate_globally_unique_identifier_name is generateGloballyUniqueIdentifierName ('' for null).
pub fn (mut e Environment) generate_globally_unique_identifier_name(name string) !IdentifierName {
	scope := unsafe { e.parent_function.scope_of() }
	return make_identifier_name(scope.generate_uid(if name == '' { 'temp' } else { name }))!
}

pub fn (mut e Environment) outline_function(func &HIRFunction, fn_type ?ReactFunctionType) {
	e.outlined_functions << OutlinedFunction{
		func:     func
		has_type: fn_type != none
		fn_type:  fn_type or { ReactFunctionType.other }
	}
}

fn (e &Environment) custom_hook_type() &Type {
	name := if e.config.enable_assume_hooks_follow_rules_of_react {
		'DefaultNonmutatingHook'
	} else {
		'DefaultMutatingHook'
	}
	return function_type(name, poly_type(), false)
}

// hook_type_if gives the type of a custom hook if one of the names is a hook's, or nil.
fn (e &Environment) hook_type_if(a string, b string) &Type {
	return if is_hook_name(a) || is_hook_name(b) { e.custom_hook_type() } else { unsafe { nil } }
}

fn is_known_react_module(name string) bool {
	return jsregexp.lower_case(name) in ['react', 'react-dom']
}

// get_global_declaration is the type of something declared out of the function, or nil.
pub fn (mut e Environment) get_global_declaration(binding &NonLocalBinding, loc SourceLocation) !&Type {
	match binding.kind {
		.module_local {
			return e.hook_type_if(binding.name, '')
		}
		.global {
			global := unsafe { e.shapes.global(binding.name) }
			return if isnil(global) { e.hook_type_if(binding.name, '') } else { global }
		}
		.import_specifier {
			if is_known_react_module(binding.module_) {
				global := unsafe { e.shapes.global(binding.imported) }
				if !isnil(global) {
					return global
				}
			} else {
				module_type := e.resolve_module_type(binding.module_)!
				if !isnil(module_type) {
					imported := e.get_property_type(module_type, property_string(binding.imported))!
					if !isnil(imported) {
						expect_hook := is_hook_name(binding.imported)
						if expect_hook != (get_hook_kind_for_type(e, imported)! != .none_) {
							return config_error('Invalid type configuration for module',
								"Expected type for `import {${binding.imported}} from '${binding.module_}'` ${to_be_a_hook(expect_hook)} based on the exported name",
								loc)
						}
						return imported
					}
				}
			}
			return e.hook_type_if(binding.imported, binding.name)
		}
		.import_default, .import_namespace {
			if is_known_react_module(binding.module_) {
				global := unsafe { e.shapes.global(binding.name) }
				if !isnil(global) {
					return global
				}
			} else {
				module_type := e.resolve_module_type(binding.module_)!
				if !isnil(module_type) {
					mut imported := unsafe { module_type }
					if binding.kind == .import_default {
						imported = e.get_property_type(module_type, property_string('default'))!
					}
					if !isnil(imported) {
						expect_hook := is_hook_name(binding.module_)
						if expect_hook != (get_hook_kind_for_type(e, imported)! != .none_) {
							return config_error('Invalid type configuration for module',
								"Expected type for `import ... from '${binding.module_}'` ${to_be_a_hook(expect_hook)} based on the module name",
								loc)
						}
						return imported
					}
				}
			}
			return e.hook_type_if(binding.name, '')
		}
	}
}

fn to_be_a_hook(expected bool) string {
	return if expected { 'to be a hook' } else { 'not to be a hook' }
}

@[unsafe]
fn (e &Environment) shape_of(receiver &Type) !&ObjectShape {
	if receiver.kind !in [.object, .function] || receiver.shape_id == '' {
		return unsafe { nil }
	}
	shape := e.shapes.shape(receiver.shape_id)
	if isnil(shape) {
		return invariant_error('[HIR] Forget internal error: cannot resolve shape ${receiver.shape_id}',
			'', generated_source)
	}
	return shape
}

// get_fallthrough_property_type is the type of any property of the receiver, or nil.
@[unsafe]
pub fn (e &Environment) get_fallthrough_property_type(receiver &Type) !&Type {
	shape := e.shape_of(receiver)!
	if isnil(shape) {
		return unsafe { nil }
	}
	return shape.properties['*'] or { unsafe { &Type(nil) } }
}

// get_property_type is the type of a property of the receiver, or nil.
pub fn (e &Environment) get_property_type(receiver &Type, property PropertyLiteral) !&Type {
	shape := unsafe { e.shape_of(receiver)! }
	if !isnil(shape) {
		if !property.is_number {
			if t := shape.properties[property.str] {
				return t
			}
		}
		if t := shape.properties['*'] {
			return t
		}
	}
	return if property.is_number {
		unsafe { &Type(nil) }
	} else {
		e.hook_type_if(property.str,
			'')
	}
}

// get_function_signature is the signature of a function type, or nil.
@[unsafe]
pub fn (e &Environment) get_function_signature(t &Type) !&FunctionSignature {
	shape := e.shape_of(t)!
	if isnil(shape) {
		return unsafe { nil }
	}
	return shape.function_type
}
