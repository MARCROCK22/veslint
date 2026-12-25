module rules

import estree
import json2

// What the rules of ESLint 10.17.0 about names and about the order of names share (camelcase, id-denylist,
// id-length, id-match, sort-keys…): the AST ESLint gives them, which in a .svelte file is the one of the
// whole document, the nodes of the references of the scopes in it, and functions of ast-utils.

// cna_document_rules read a .svelte file as ESLint has it (cna_file): what they report is already at the
// offsets of the file (svelte_move_findings).
const cna_document_rules = [camelcase, id_denylist, id_length, id_match, unicorn_id_match,
	no_underscore_dangle, new_cap, func_style, capitalized_comments, no_inline_comments, sort_imports,
	sort_keys, one_var, no_duplicate_imports]

// CnaFile is the AST ESLint gives to a rule. For a .svelte file, whose lint code has the template's
// expressions in wrappers, it is svelte-eslint-parser's: the Svelte nodes are in it with a placeholder type
// and their name in EsTree.foreign (svelte_selector_tree), and the offsets are the ones of the file.
struct CnaFile {
	root     C.vt_node
	abs_path string
	t        &estree.EsTree
	steps    []estree.Step // the traversal of ESLint
	tokens   &SourceTokens // at the offsets of the file too
	src      string        // the text of the file
	svelte   bool
mut:
	// The names of a .svelte file by range, for the references of the lint code (cna_id).
	ids     map[u64]int
	indexed bool
}

// cna_file is the AST of the file, or none when it has syntax errors.
fn (mut c Checker) cna_file(root C.vt_node, abs_path string) ?CnaFile {
	t := c.es_tree(root, abs_path)?
	if !c.is_svelte() {
		return CnaFile{
			root:     root
			abs_path: abs_path
			t:        t
			steps:    t.steps()
			tokens:   c.un_tokens(t)
			src:      c.src
		}
	}
	if c.svelte.document_tree == unsafe { nil } {
		document := svelte_selector_tree(c.svelte.doc)
		for step in c.sv_steps() {
			c.svelte.document_steps << estree.Step{
				node:  document.index(step.node)
				leave: step.leave
			}
		}
		c.svelte.document_tree = &estree.EsTree{
			nodes:         document.t.nodes
			lists:         document.t.lists
			root:          document.t.root
			src:           document.t.src
			line_starts:   document.t.line_starts
			line_units:    document.t.line_units
			foreign:       document.t.foreign
			foreign_props: document.t.foreign_props
		}
	}
	return CnaFile{
		root:     root
		abs_path: abs_path
		t:        c.svelte.document_tree
		steps:    c.svelte.document_steps
		tokens:   c.svelte_source_tokens()
		src:      c.svelte.doc.src
		svelte:   true
	}
}

// comment_value is the `value` of a comment: its text without the marks.
fn (file &CnaFile) comment_value(comment SourceToken) string {
	end := if comment.kind == .block_comment { comment.end - 2 } else { comment.end }
	return file.src[comment.start + 2..end]
}

// cna_line is the line of `loc` at an offset of the file, from 0. The ones of vue-eslint-parser only end at a
// line feed.
fn (c &Checker) cna_line(t &estree.EsTree, offset int) int {
	return if c.is_vue() { c.vue.doc.loc(offset).line - 1 } else { t.line_of(offset) }
}

// cna_id is the Identifier or the JSXIdentifier (a node of the file's AST) of a reference or a definition
// of the scope tree. In a .svelte file, whose scope tree is the one of the lint code, it is the name at the
// same place, and none for a name only the lint code has.
fn (mut c Checker) cna_id(mut file CnaFile, name C.vt_node) ?int {
	lint := c.es_tree(file.root, file.abs_path)?
	node := c.un_reference_node(lint, name)?
	if !file.svelte {
		return node
	}
	doc := c.svelte.doc
	start := doc.lint_to_file(lint.nodes[node].start, false)
	end := doc.lint_end_to_file(lint.nodes[node].end)
	if start < 0 || end < 0 {
		return none
	}
	if !file.indexed {
		file.indexed = true
		for step in file.steps {
			if !step.leave && file.t.typ(step.node) in [.identifier, .jsx_identifier] {
				// The last one of a range: the value of a shorthand property, not its key.
				n := file.t.nodes[step.node]
				file.ids[cna_range_key(n.start, n.end)] = step.node
			}
		}
	}
	found := file.ids[cna_range_key(start, end)] or { return none }
	parent := cna_parent(file.t, found)
	if parent >= 0 && file.t.typ(parent) == .export_specifier {
		return file.t.node(parent, .local) or { found }
	}
	return found
}

@[inline]
fn cna_range_key(start int, end int) u64 {
	return (u64(u32(start)) << 32) | u64(u32(end))
}

// cna_is_global_reference ports isReferenceToGlobalVariable of id-denylist and id-match: the node is a
// reference to a variable of the global scope the file does not declare.
fn (mut c Checker) cna_is_global_reference(mut file CnaFile, node int) bool {
	tree := c.scope_tree(file.root)
	v := tree.own_variable(tree.global_scope(), file.t.string_of(node, .name) or { return false })
	if v < 0 || tree.variables[v].defs.len > 0 {
		return false
	}
	for r in tree.variables[v].references {
		reference := tree.references[r]
		if !reference.virtual && (c.cna_id(mut file, reference.identifier) or { -1 }) == node {
			return true
		}
	}
	return false
}

// ---- the AST

@[inline]
fn cna_parent(t &estree.EsTree, node int) int {
	return if node < 0 { -1 } else { t.nodes[node].parent }
}

// cna_is: the node is there and has the type.
@[inline]
fn cna_is(t &estree.EsTree, node int, typ estree.NodeType) bool {
	return node >= 0 && t.typ(node) == typ
}

// cna_child is a property of the node that is a node, -1 for none.
@[inline]
fn cna_child(t &estree.EsTree, node int, key estree.Key) int {
	return if node < 0 { -1 } else { t.node(node, key) or { -1 } }
}

// cna_has: `node[key] === child`.
@[inline]
fn cna_has(t &estree.EsTree, node int, key estree.Key, child int) bool {
	return node >= 0 && child >= 0 && (t.node(node, key) or { -1 }) == child
}

@[inline]
fn cna_flag(t &estree.EsTree, node int, key estree.Key) bool {
	return node >= 0 && (t.flag(node, key) or { false })
}

// cna_body is `node.body` when it is an array: the statements of a block, of a Program…, and of a script of
// a .svelte file.
fn cna_body(t &estree.EsTree, node int) []int {
	if node < 0 {
		return []int{}
	}
	if list := t.list(node, .body) {
		return list
	}
	for given in t.foreign_props_of(node) {
		if given.name == 'body' && given.prop.kind == .list {
			return t.lists[given.prop.idx]
		}
	}
	return []int{}
}

// cna_same_name: `a.name === b.name`, true too when neither has a name.
fn cna_same_name(t &estree.EsTree, a int, b int) bool {
	name_a := t.string_of(a, .name) or { return t.string_of(b, .name) == none }
	name_b := t.string_of(b, .name) or { return false }
	return name_a == name_b
}

// cna_module_export_name ports getModuleExportName: of an Identifier or a string Literal.
fn cna_module_export_name(t &estree.EsTree, node int) string {
	if node < 0 {
		return ''
	}
	return if t.typ(node) == .identifier {
		t.string_of(node, .name) or { '' }
	} else {
		t.string_of(node, .value) or { '' }
	}
}

// cna_is_import_attribute_key ports isImportAttributeKey: the name of an attribute of an import or an
// export, or of the options of an `import(…)`.
fn cna_is_import_attribute_key(t &estree.EsTree, node int) bool {
	parent := cna_parent(t, node)
	if cna_is(t, parent, .import_attribute) && cna_has(t, parent, .key, node) {
		return true
	}
	object := cna_parent(t, parent)
	if !cna_is(t, parent, .property) || cna_flag(t, parent, .computed)
		|| !cna_is(t, object, .object_expression) {
		return false
	}
	if !cna_has(t, parent, .key, node) && !(cna_has(t, parent, .value, node)
		&& cna_flag(t, parent, .shorthand) && !cna_flag(t, parent, .method)) {
		return false
	}
	owner := cna_parent(t, object)
	if cna_is(t, owner, .import_expression) && cna_has(t, owner, .options, object) {
		return true
	}
	return cna_is(t, owner, .property) && cna_has(t, owner, .value, object)
		&& cna_is_import_attribute_key(t, cna_child(t, owner, .key))
}

// cna_is_assignment_target ports isAssignmentTarget of camelcase and id-denylist.
fn cna_is_assignment_target(t &estree.EsTree, node int) bool {
	parent := cna_parent(t, node)
	if parent < 0 {
		return false
	}
	return match t.typ(parent) {
		.assignment_expression, .assignment_pattern {
			cna_has(t, parent, .left, node)
		}
		.property {
			cna_is(t, cna_parent(t, parent), .object_pattern) && cna_has(t, parent, .value, node)
		}
		.array_pattern, .rest_element {
			true
		}
		else {
			false
		}
	}
}

// cna_binding_owner is what declares a name of a pattern: its VariableDeclarator, its CatchClause, the
// function it is a parameter of… (the first node above it that is no part of a pattern).
fn cna_binding_owner(t &estree.EsTree, name int) int {
	mut node := cna_parent(t, name)
	for node >= 0 && t.typ(node) in [.object_pattern, .array_pattern, .property, .assignment_pattern,
		.rest_element, .ts_parameter_property] {
		node = cna_parent(t, node)
	}
	return node
}

// ---- options

// cna_integer reads an option that is an integer, none without it.
fn cna_integer(o OptionObject, key string) ?f64 {
	value := o.values[key] or { return none }
	return json_number(value)
}

// cna_regexps are the regular expressions of an option that is a list of texts, with the `u` flag.
fn (mut c Checker) cna_regexps(sources []string) ![]UncRegexp {
	mut out := []UncRegexp{cap: sources.len}
	for source in sources {
		out << c.unc_regexp(source, 'u')!
	}
	return out
}

// cna_after_first are the options after the first one.
fn cna_after_first(options []json2.Any) []json2.Any {
	return if options.len > 1 { options[1..] } else { []json2.Any{} }
}
