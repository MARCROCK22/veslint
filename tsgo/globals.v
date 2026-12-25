module tsgo

// The declarations a file without imports and exports (a script) gives the global scope of its
// program, read from its AST.

const kind_method_declaration = u32(175)
const kind_set_accessor = u32(179)
const kind_function_expression = u32(219)
const kind_arrow_function = u32(220)
const kind_class_expression = u32(232)
const kind_variable_declaration_list = u32(262)
const kind_function_declaration = u32(263)
const kind_class_declaration = u32(264)
const kind_module_declaration = u32(268)

// node_flags_block_scoped are the NodeFlags of `let`, `const` and `using` (BlockScoped).
const node_flags_block_scoped = u32(7)

// global_declarations are the names the statements of the file declare, each with the text of its
// declarations: those of the file and the `var` of its blocks.
pub fn (t &AstTree) global_declarations() map[string][]string {
	mut out := map[string][]string{}
	for statement in t.node_children(source_file_index) {
		kind := t.node_kind(statement)
		if kind >= kind_function_declaration && kind <= kind_module_declaration {
			name := t.node_text(t.node_child(statement, 'name'))
			if name != '' {
				out[name] << t.node_source_text(statement)
			}
			continue
		}
		t.global_variables(statement, true, mut out)
	}
	return out
}

// global_variables adds the variables declared under a node that is no function and no class: any at
// the top, a `var` in a block.
fn (t &AstTree) global_variables(node int, top bool, mut out map[string][]string) {
	kind := t.node_kind(node)
	if (kind >= kind_method_declaration && kind <= kind_set_accessor)
		|| kind in [kind_function_expression, kind_arrow_function, kind_class_expression]
		|| (kind >= kind_function_declaration && kind <= kind_module_declaration) {
		return
	}
	if kind == kind_variable_declaration_list
		&& (t.node_flags(node) & node_flags_block_scoped == 0 || (top && t.node_kind(t.node_parent(node)) == 244)) {
		text := t.node_source_text(node)
		for declaration in t.node_children(node) {
			t.bound_names(t.node_child(declaration, 'name'), text, mut out)
		}
	}
	for child in t.node_children(node) {
		t.global_variables(child, top && kind == 244, mut out)
	}
}

// bound_names adds the names of a binding: an identifier or a pattern.
fn (t &AstTree) bound_names(binding int, text string, mut out map[string][]string) {
	if name := t.identifier_name(binding) {
		out[name] << text
		return
	}
	for element in t.node_children(binding) {
		name := t.node_child(element, 'name')
		if name != 0 {
			t.bound_names(name, text, mut out)
		}
	}
}

fn (t &AstTree) identifier_name(node int) ?string {
	name := t.node_text(node)
	return if name == '' { none } else { name }
}
