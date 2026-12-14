module react_compiler

// Port of what Globals.ts, TypeSchema.ts and DefaultModuleTypeProvider.ts do at run time: the types of
// the modules the compiler knows. (The globals are in shapes_table.v.) A `moduleTypeProvider` is a
// function, which no configuration veslint reads can have.

// TypeConfig is the description of the type of a module's export.
struct TypeConfig {
	kind               TypeConfigKind
	type_name          string // .type_
	properties         []TypeConfigProperty
	return_type        &TypeConfig = unsafe { nil }
	rest_param         Effect
	known_incompatible string
}

enum TypeConfigKind {
	object
	function
	hook
	any
}

struct TypeConfigProperty {
	name string
	typ  &TypeConfig
}

// default_module_type is defaultModuleTypeProvider: the libraries that do not work with the compiler.
fn default_module_type(name string) ?TypeConfig {
	any := &TypeConfig{
		kind: .any
	}
	hook, config := match name {
		'react-hook-form' {
			'useForm', &TypeConfig{
				kind:        .hook
				rest_param:  .freeze
				return_type: &TypeConfig{
					kind:       .object
					properties: [
						TypeConfigProperty{'watch', &TypeConfig{
							kind:               .function
							rest_param:         .read
							return_type:        any
							known_incompatible: "React Hook Form's `useForm()` API returns a `watch()` function which cannot be memoized safely."
						}},
					]
				}
			}
		}
		'@tanstack/react-table' {
			'useReactTable', &TypeConfig{
				kind:               .hook
				rest_param:         .read
				return_type:        any
				known_incompatible: "TanStack Table's `useReactTable()` API returns functions that cannot be memoized safely"
			}
		}
		'@tanstack/react-virtual' {
			'useVirtualizer', &TypeConfig{
				kind:               .hook
				rest_param:         .read
				return_type:        any
				known_incompatible: "TanStack Virtual's `useVirtualizer()` API returns functions that cannot be memoized safely"
			}
		}
		else {
			return none
		}
	}
	return TypeConfig{
		kind:       .object
		properties: [TypeConfigProperty{hook, config}]
	}
}

// resolve_module_type is the type of a module, or nil.
fn (mut e Environment) resolve_module_type(name string, loc SourceLocation) !&Type {
	if name in e.module_types {
		return e.module_types[name] or { unsafe { &Type(nil) } }
	}
	mut t := unsafe { &Type(nil) }
	if name == 'react-native-reanimated' && e.config.enable_custom_type_definition_for_reanimated {
		t = e.reanimated_module_type()
	} else if config := default_module_type(name) {
		t = e.install_type_config(&config)
	}
	e.module_types[name] = t
	return t
}

// add_shape adds a shape without a name to the types of the function.
fn (mut e Environment) add_shape(shape &ObjectShape) string {
	if isnil(e.shapes.base) {
		// The default shapes are the file's: the ones of the function go on top.
		e.shapes = &ShapeRegistry{
			base: e.shapes
		}
	}
	id := '<generated_${e.program_context.next_anonymous_shape}>'
	e.program_context.next_anonymous_shape++
	e.shapes.shapes[id] = shape
	return id
}

// install_type_config is installTypeConfig.
fn (mut e Environment) install_type_config(config &TypeConfig) &Type {
	match config.kind {
		.any {
			return poly_type()
		}
		.function {
			return_type := e.install_type_config(config.return_type)
			id := e.add_shape(&ObjectShape{
				function_type: &FunctionSignature{
					has_rest_param:     true
					rest_param:         config.rest_param
					return_type:        return_type
					return_value_kind:  .mutable
					callee_effect:      .read
					known_incompatible: config.known_incompatible
					keys:               'positionalParams,restParam,calleeEffect,returnType,returnValueKind,noAlias,mutableOnlyIfOperandsAreMutable,aliasing,knownIncompatible,hookKind'
				}
			})
			return function_type(id, return_type, false)
		}
		.hook {
			return_type := e.install_type_config(config.return_type)
			id := e.add_shape(&ObjectShape{
				function_type: &FunctionSignature{
					has_rest_param:     true
					rest_param:         config.rest_param
					return_type:        return_type
					return_value_kind:  .frozen
					callee_effect:      .read
					hook_kind:          .custom
					known_incompatible: config.known_incompatible
					keys:               'hookKind,positionalParams,restParam,calleeEffect,returnType,returnValueKind,noAlias,aliasing,knownIncompatible'
				}
			})
			return function_type(id, return_type, false)
		}
		.object {
			mut shape := &ObjectShape{}
			for property in config.properties {
				shape.properties[property.name] = e.install_type_config(property.typ)
			}
			return object_type(e.add_shape(shape))
		}
	}
}

// reanimated_module_type is getReanimatedModuleType.
fn (mut e Environment) reanimated_module_type() &Type {
	mut shape := &ObjectShape{}
	for name in ['useFrameCallback', 'useAnimatedStyle', 'useAnimatedProps', 'useAnimatedScrollHandler',
		'useAnimatedReaction', 'useWorkletCallback'] {
		shape.properties[name] = e.reanimated_function(.freeze, poly_type(), .frozen, .custom)
	}
	for name in ['useSharedValue', 'useDerivedValue'] {
		shape.properties[name] = e.reanimated_function(.freeze, object_type('ReanimatedSharedValueId'),
			.mutable, .custom)
	}
	for name in ['withTiming', 'withSpring', 'createAnimatedPropAdapter', 'withDecay', 'withRepeat',
		'runOnUI', 'executeOnUIRuntimeSync'] {
		shape.properties[name] = e.reanimated_function(.read, poly_type(), .mutable, .none_)
	}
	return object_type(e.add_shape(shape))
}

fn (mut e Environment) reanimated_function(rest Effect, return_type &Type, kind ValueKind, hook HookKind) &Type {
	id := e.add_shape(&ObjectShape{
		function_type: &FunctionSignature{
			has_rest_param:    true
			rest_param:        rest
			return_type:       return_type
			return_value_kind: kind
			callee_effect:     .read
			hook_kind:         hook
			no_alias:          true
			keys:              if hook == .custom {
				'positionalParams,restParam,returnType,returnValueKind,noAlias,calleeEffect,hookKind,aliasing'
			} else {
				'positionalParams,restParam,returnType,calleeEffect,returnValueKind,noAlias,aliasing,hookKind'
			}
		}
	})
	return function_type(id, return_type, false)
}

// signature_argument is signatureArgument: a place of an AliasingSignature.
fn signature_argument(id int) &Place {
	return &Place{
		identifier: &Identifier{
			id:             id
			declaration_id: id
			mutable_range:  &MutableRange{}
			type_:          &Type{}
		}
	}
}
