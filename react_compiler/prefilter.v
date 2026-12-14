module react_compiler

import estree

// What RunReactCompiler.ts does with a file before the compiler: the quick check of the names, and the
// parser that the name of the file chooses.

// may_contain_react_code is mayContainReactCode: whether something of the top level has the name of a
// component or of a hook. It reads ESLint's tree.
pub fn may_contain_react_code(t &estree.EsTree) bool {
	for statement in t.list(t.root, .body) or { []int{} } {
		if statement >= 0 && has_react_declaration(t, statement) {
			return true
		}
	}
	return false
}

fn has_react_name(t &estree.EsTree, id int) bool {
	name := t.string_of(id, .name) or { return false }
	return is_capitalized(name) || is_hook_name(name)
}

fn has_react_declaration(t &estree.EsTree, node int) bool {
	match t.typ(node) {
		.export_named_declaration {
			return has_react_declaration(t, t.node(node, .declaration) or { return false })
		}
		.export_default_declaration {
			declaration := t.node(node, .declaration) or { return false }
			typ := t.typ(declaration)
			if typ in [.function_expression, .arrow_function_expression]
				|| (typ == .function_declaration && t.node(declaration, .id) == none) {
				return true
			}
			return has_react_declaration(t, declaration)
		}
		.function_declaration {
			return has_react_name(t, t.node(node, .id) or { return false })
		}
		.variable_declaration {
			for declarator in t.list(node, .declarations) or { []int{} } {
				id := t.node(declarator, .id) or { continue }
				init := t.node(declarator, .init) or { continue }
				if t.typ(id) == .identifier
					&& t.typ(init) in [.function_expression, .arrow_function_expression]
					&& has_react_name(t, id) {
					return true
				}
			}
		}
		else {}
	}
	return false
}

// hermes_rejects: hermes-parser, which the plugin uses for a file that is not `.ts` or `.tsx`, does not
// parse the file. It reads TypeScript's types as Flow's, which covers most of them; these are the
// constructions it has an error for (tests/react-compiler/hermes_cases.mjs). A call with type arguments
// is for it two comparisons, `f < T > (x)`; here it counts as rejected.
fn hermes_rejects(t &estree.EsTree) bool {
	for i in 0 .. t.nodes.len {
		match t.typ(i) {
			.ts_type_assertion, .ts_non_null_expression, .ts_satisfies_expression,
			.ts_parameter_property, .ts_empty_body_function_expression,
			.ts_import_equals_declaration,
			.ts_export_assignment, .ts_namespace_export_declaration, .ts_optional_type,
			.ts_import_type, .ts_template_literal_type, .ts_constructor_type, .decorator,
			.import_attribute, .accessor_property, .ts_abstract_property_definition,
			.ts_abstract_method_definition, .ts_abstract_accessor_property {
				return true
			}
			.ts_module_declaration {
				id := t.node(i, .id) or { return true }
				if t.typ(id) != .literal {
					return true
				}
			}
			.property_definition, .method_definition {
				if t.string_of(i, .accessibility) != none || t.flag(i, .readonly) or { false }
					|| t.flag(i, .optional) or { false } || t.flag(i, .definite) or { false }
					|| t.flag(i, .override) or { false } {
					return true
				}
			}
			.class_declaration {
				if t.flag(i, .abstract_) or { false } {
					return true
				}
			}
			.class_body {
				for member in t.list(i, .body) or { []int{} } {
					if t.typ(member) == .ts_index_signature {
						return true
					}
				}
			}
			.ts_enum_declaration {
				if t.flag(i, .const_) or { false } || !is_flow_enum(t, i) {
					return true
				}
			}
			.export_specifier {
				if t.string_of(i, .export_kind) or { '' } == 'type' {
					return true
				}
			}
			.ts_method_signature {
				if t.flag(i, .optional) or { false } {
					return true
				}
			}
			.ts_property_signature {
				if t.flag(i, .readonly) or { false } {
					return true
				}
			}
			.ts_type_operator {
				if t.string_of(i, .operator) or { '' } != 'keyof' {
					return true
				}
			}
			.ts_mapped_type {
				readonly := t.prop(i, .readonly) or { estree.Prop{} }
				optional := t.prop(i, .optional) or { estree.Prop{} }
				if t.node(i, .name_type) != none || readonly.b || readonly.str != ''
					|| optional.str == '-' {
					return true
				}
			}
			.ts_type_literal, .ts_interface_body {
				key := if t.typ(i) == .ts_type_literal {
					estree.Key.members
				} else {
					estree.Key.body
				}
				members := t.list(i, key) or { []int{} }
				for k, member in members {
					// A line break does not separate two members.
					if k < members.len - 1 && t.src[t.nodes[member].end - 1] !in [`;`, `,`] {
						return true
					}
				}
			}
			.ts_declare_function {
				if !t.flag(i, .declare_) or { false } {
					return true
				}
			}
			.ts_type_parameter {
				if t.flag(i, .const_) or { false } {
					return true
				}
			}
			.variable_declarator {
				if t.flag(i, .definite) or { false } {
					return true
				}
			}
			.assignment_expression {
				if t.typ(t.node(i, .left) or { continue }) == .ts_as_expression {
					return true
				}
			}
			.call_expression, .new_expression, .tagged_template_expression,
			.ts_instantiation_expression {
				if t.node(i, .type_arguments) != none {
					return true
				}
			}
			else {}
		}
	}
	return false
}

// is_flow_enum: all the members of an enum have a literal of the same type, or none has a value.
fn is_flow_enum(t &estree.EsTree, i int) bool {
	members := if body := t.node(i, .body) {
		t.list(body, .members) or { []int{} }
	} else {
		t.list(i, .members) or { []int{} }
	}
	mut kinds := map[string]bool{}
	for member in members {
		id := t.node(member, .id) or { return false }
		if t.typ(id) != .identifier {
			return false
		}
		init := t.node(member, .initializer) or {
			kinds['none'] = true
			continue
		}
		if t.typ(init) != .literal {
			return false
		}
		kinds[(t.prop(init, .value) or { return false }).kind.str()] = true
	}
	return kinds.len <= 1
}

// parsed_by_hermes: the plugin gives the files with another extension to hermes-parser.
fn parsed_by_hermes(filename string) bool {
	return !filename.ends_with('.ts') && !filename.ends_with('.tsx')
}

// lint gives the events of a file, from ESLint's tree, as runReactCompiler does. `comments` are the
// ones of the file, in order; only the options that look for suppressions read them
// (Options.reads_comments). No events when nothing has the name of a component or a hook, and when the
// plugin's parser would reject the file: `skipped` has the error then.
pub fn lint(t &estree.EsTree, source string, filename string, options Options, comments []Comment) Result {
	if !options.assume_react_code && !may_contain_react_code(t) {
		return Result{}
	}
	if parsed_by_hermes(filename) && hermes_rejects(t) {
		return Result{
			skipped: 'hermes-parser'
		}
	}
	program := new_program(t, source, filename, options, comments) or {
		return Result{
			skipped: err.msg()
		}
	}
	return run(program)
}
