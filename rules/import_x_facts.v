module rules

import estree
import importx
import jsregexp
import offsets
import svelte
import treesitter
import tsgo
import tsparse
import vue

// The parser's reading of a module for the rules of eslint-plugin-import-x 4.20.4: a port of
// src/core/ast-module.ts, which says what the module exports and imports (importx.ModuleFacts). The
// modules it names are not looked for here. No closure may capture the tree of a module here: V keeps it
// until the lint of the file that asked ends, and one file can ask for all the modules of the project.

// SyntaxProblem is the error a parser gives for a text.
struct SyntaxProblem {
	message string
	line    int // from 1; 0 without a place
	column  int // from 0
}

// finding is ESLint's fatal problem for the linted file.
fn (p &SyntaxProblem) finding() Finding {
	return Finding{
		stmt:             treesitter.Ident{
			start_byte: 0
			row:        if p.line == 0 { -1 } else { 0 }
		}
		rule:             problem_rule
		message_id:       'fatal'
		text:             'Parsing error: ${p.message}'
		column_from_zero: true
		fixed_line:       p.line
		fixed_column:     p.column + 1
		no_end:           p.line == 0
	}
}

// IxModuleSource is a parsed module: its tree, with its comments in order (offsets of the tree's text).
struct IxModuleSource {
	t        estree.EsTree
	comments [][2]int
	// svelte: the component, whose statements are not in the Program for the parser.
	svelte &svelte.Document = unsafe { nil }
	// src is the text the comments are read from.
	src string
}

// ix_parse_module ports analyzeAstModule: the facts of a module as the parser of its extension reads it,
// nil for what is not one.
fn ix_parse_module(request importx.ParseRequest) &importx.ModuleFacts {
	nothing := unsafe { &importx.ModuleFacts(nil) }
	src := ix_hashbang_comment(request.src)
	extension := importx.extname(request.path)
	if request.parser == .svelte && !(extension in ['.ts', '.js']
		&& request.path.all_before_last('.').ends_with('.svelte')) {
		return ix_parse_svelte_module(request, src)
	}
	if request.parser == .vue && extension == '.vue' {
		return ix_parse_vue_module(request, src)
	}
	tsx := match extension {
		'.ts', '.mts', '.cts' { false }
		'.tsx', '.js', '.mjs', '.cjs', '.jsx' { true }
		else { request.jsx }
	}
	parser := (if tsx { treesitter.new_tsx_parser() } else { treesitter.new_parser() }) or {
		return nothing
	}
	defer {
		parser.close()
	}
	parsed := tsparse.parse(parser.ts_parser(), src, request.path) or { return nothing }
	defer {
		treesitter.rows_free(parsed.rows)
	}
	if parsed.rejected {
		if request.parser == .other {
			return nothing
		}
		mut line, mut column := 1, 0
		mut message := 'Unexpected token'
		if parsed.diagnostics.len > 0 {
			message = parsed.diagnostics[0].text
			line, column = ts_line_and_character(src, parsed.diagnostics[0].pos)
		}
		return ix_failed_module(request, SyntaxProblem{message, line, column})
	}
	root := treesitter.root_node(parsed.rows)
	t := estree.convert_with(root, src, tsx, ix_estree_options(parsed.typescript)) or {
		return nothing
	}
	mut comments := [][2]int{}
	if request.marked {
		for node in treesitter.nodes_of_kind(root, c'comment') {
			comments << [treesitter.node_start(node), treesitter.node_end(node)]!
		}
	}
	return unsafe {
		ix_module_facts(request, IxModuleSource{
			t:        t
			comments: comments
			src:      src
		})
	}
}

// ix_hashbang_comment is the text `parse` gives a parser: as ESLint, it makes a comment of a hashbang.
fn ix_hashbang_comment(src string) string {
	return if src.len > 2 && src.starts_with('#!') && src[2] !in [`\n`, `\r`] {
		'//' + src[2..]
	} else {
		src
	}
}

fn ix_estree_options(typescript bool) estree.Options {
	return estree.Options{
		module:          true
		typescript_rows: typescript
		regexp_valid:    fn (pattern string, flags string) bool {
			return jsregexp.regexp_new(estree.utf16_units(pattern), flags) != none
		}
	}
}

fn ix_failed_module(request importx.ParseRequest, problem SyntaxProblem) &importx.ModuleFacts {
	return importx.new_facts(importx.ModuleFacts{
		error:  if request.no_parse {
			importx.ModuleError{
				message: 'Parser must expose a `parse` or `parseForESLint` method'
				line:    -1
			}
		} else {
			importx.ModuleError{
				message: problem.message
				line:    problem.line
				column:  problem.column
			}
		}
		marked: request.marked
	})
}

// ix_parse_vue_module reads a module with vue-eslint-parser.
fn ix_parse_vue_module(request importx.ParseRequest, src string) &importx.ModuleFacts {
	nothing := unsafe { &importx.ModuleFacts(nil) }
	parsers := vue.new_parsers() or { return nothing }
	defer {
		parsers.close()
	}
	mut doc := vue.parse_sfc_with(src, vue.Options{
		script_jsx:   request.jsx
		fragment_jsx: request.jsx
	}, parsers) or { return nothing }
	defer {
		doc.free()
	}
	script := &doc.script
	if script.type_export || script.has_error || script.setup_error {
		if problem := vue_syntax_problem(doc) {
			return ix_failed_module(request, problem)
		}
	}
	if script.scripts.len == 0 {
		return nothing
	}
	mut line_units := [0]
	line_units << doc.line_terminators
	mut comments := [][2]int{}
	if script.has_es {
		for comment in script.comments {
			comments << [comment.start, comment.end]!
		}
		return unsafe {
			ix_module_facts(request, IxModuleSource{
				t:        estree.EsTree{
					...script.es
					src:         src
					line_starts: doc.line_starts.clone()
					line_units:  line_units
				}
				comments: comments
				src:      src
			})
		}
	}
	// The script is JavaScript, which vue/ does not read.
	parser := (if request.jsx { treesitter.new_tsx_parser() } else { treesitter.new_parser() }) or {
		return nothing
	}
	defer {
		parser.close()
	}
	parsed := tsparse.parse(parser.ts_parser(), script.masked, request.path) or { return nothing }
	defer {
		treesitter.rows_free(parsed.rows)
	}
	if parsed.rejected {
		if parsed.diagnostics.len == 0 {
			return nothing
		}
		loc := doc.loc(offsets.byte_offset(script.masked, parsed.diagnostics[0].pos))
		return ix_failed_module(request, SyntaxProblem{parsed.diagnostics[0].text, loc.line, loc.column})
	}
	root := treesitter.root_node(parsed.rows)
	tree := estree.convert_with(root, script.masked, request.jsx,
		ix_estree_options(parsed.typescript)) or { return nothing }
	for node in treesitter.nodes_of_kind(root, c'comment') {
		comments << [treesitter.node_start(node), treesitter.node_end(node)]!
	}
	return unsafe {
		ix_module_facts(request, IxModuleSource{
			t:        estree.EsTree{
				...tree
				src:         src
				line_starts: doc.line_starts.clone()
				line_units:  line_units
			}
			comments: comments
			src:      src
		})
	}
}

// ix_parse_svelte_module reads a module with svelte-eslint-parser, for which every file is a component:
// its Program has no import nor export, and only the `import()` of its code is seen.
fn ix_parse_svelte_module(request importx.ParseRequest, src string) &importx.ModuleFacts {
	nothing := unsafe { &importx.ModuleFacts(nil) }
	parsers := svelte.new_parsers() or { return nothing }
	defer {
		parsers.close()
	}
	mut doc := svelte.parse_svelte_options(src, parsers, svelte.ParseOptions{
		jsx: request.jsx
	}) or { return nothing }
	defer {
		doc.free()
	}
	if problem := svelte_syntax_problem(doc) {
		return ix_failed_module(request, problem)
	}
	mut comments := [][2]int{}
	for comment in doc.comments {
		comments << [comment.start, comment.end]!
	}
	return unsafe {
		ix_module_facts(request, IxModuleSource{
			t:        estree.EsTree{
				...doc.es
				src: src
			}
			comments: comments
			svelte:   doc
			src:      src
		})
	}
}

// IxModuleWalk is the Walk of ast-module.ts: what the statements of a module add to its facts.
struct IxModuleWalk {
	source  &IxModuleSource
	marked  bool
	interop bool
mut:
	own_exports  []importx.OwnExport
	own_index    map[string]int
	reexports    []importx.Reexport
	named_at     map[string]int
	star_exports []importx.StarExport
	imports      []importx.ImportDeclaration
	default_name ?importx.DefaultName
	// namespaces: the specifier of each name that is the namespace of a module, for a later statement.
	namespaces map[string]string
	bindings   map[string]IxBinding
}

// IxBinding is a LocalBinding: what exporting a name of the module exports.
struct IxBinding {
	kind      importx.ExportKind
	type_only bool
	alias     ?importx.ImportAlias
}

// ix_module_facts is the part of analyzeAstModule after the parse.
@[unsafe]
fn ix_module_facts(request importx.ParseRequest, source IxModuleSource) &importx.ModuleFacts {
	t := &source.t
	mut walk := IxModuleWalk{
		source:  &source
		marked:  request.marked
		interop: request.interop
	}
	dynamic := request.src.contains('import') && walk.dynamic_imports()
	body := if source.svelte != unsafe { nil } { []int{} } else { ix_body(t, t.root) }
	es_module := body.any(t.typ(it) in [.import_declaration, .export_default_declaration,
		.export_named_declaration, .export_all_declaration, .ts_export_assignment])
	if !dynamic && !es_module {
		return unsafe { &importx.ModuleFacts(nil) }
	}
	if body.any(t.typ(it) in [.export_default_declaration, .export_named_declaration]) {
		walk.bindings = ix_module_bindings(t, body)
	}
	for node in body {
		match t.typ(node) {
			.import_declaration {
				walk.edge(node)
				for specifier in t.list(node, .specifiers) or { []int{} } {
					if t.typ(specifier) == .import_namespace_specifier {
						walk.namespaces[prm_name(t, prm_child(t, specifier, .local))] = ix_source_value(t,
							node)
						break
					}
				}
			}
			.export_default_declaration {
				walk.export_default(node)
			}
			.export_all_declaration {
				walk.export_all(node)
			}
			.export_named_declaration {
				walk.export_named(node)
			}
			.ts_export_assignment {
				walk.export_assignment(node, body)
			}
			else {}
		}
	}
	mut surface := IxSurface{}
	for node in body {
		one := ix_statement_surface(t, node)
		surface.exports += one.exports
		surface.declarations += one.declarations
	}
	return importx.new_facts(importx.ModuleFacts{
		format:         if es_module {
			importx.ModuleFormat.es_module
		} else {
			importx.ModuleFormat.ambiguous
		}
		own_exports:    walk.own_exports
		reexports:      walk.reexports
		star_exports:   walk.star_exports
		imports:        walk.imports
		default_name:   walk.default_name
		surface:        importx.ModuleSurface{surface.exports, surface.declarations}
		marked:         request.marked
		module_comment: walk.module_comment()
	})
}

// dynamic_imports ports scanDynamicImports: whether the module has an `import()`.
fn (mut w IxModuleWalk) dynamic_imports() bool {
	t := &w.source.t
	mut found := false
	for node in ix_nodes(t, [.import_expression]) {
		found = true
		w.declaration(prm_child(t, node, .source), false, true, importx.Imported{
			namespace: true
		})
	}
	return found
}

// declaration ports addImportDeclaration with the string that names the module.
fn (mut w IxModuleWalk) declaration(source int, types_only bool, dynamic bool, imported ?importx.Imported) {
	t := &w.source.t
	value := ix_string(t, source) or { return }
	start := t.nodes[source].start
	mut line, mut column := 0, 0
	if w.source.svelte == unsafe { nil } {
		line, column = t.line_column(start)
	} else {
		loc := w.source.svelte.loc(start)
		line, column = loc.line, loc.column
	}
	w.imports << importx.ImportDeclaration{
		specifier:  value.clone()
		line:       line
		column:     column
		dynamic:    dynamic
		types_only: types_only
		imported:   imported
	}
}

// ix_is_kind_type: `type` or `typeof` is written before the names of a declaration, or before one.
fn ix_is_kind_type(t &estree.EsTree, node int) bool {
	return t.string_of(node, .import_kind) or { '' } in ['type', 'typeof']
		|| t.string_of(node, .export_kind) or { '' } == 'type'
}

// edge ports captureEdge.
fn (mut w IxModuleWalk) edge(node int) {
	t := &w.source.t
	specifiers := t.list(node, .specifiers) or { []int{} }
	mut only_types := specifiers.len > 0
	mut imported := []string{}
	mut has_default := false
	mut has_namespace := false
	for specifier in specifiers {
		match t.typ(specifier) {
			.import_specifier {
				name := ix_value(t, prm_child(t, specifier, .imported))
				if name !in imported {
					imported << name.clone()
				}
			}
			.import_default_specifier {
				has_default = true
			}
			.import_namespace_specifier {
				has_namespace = true
			}
			else {}
		}
		only_types = only_types && ix_is_kind_type(t, specifier)
	}
	w.declaration(prm_child(t, node, .source), ix_is_kind_type(t, node) || only_types, false, importx.Imported{
		names:     imported
		default:   has_default
		namespace: has_namespace
	})
}

// export_default ports handleExportDefault.
fn (mut w IxModuleWalk) export_default(node int) {
	t := &w.source.t
	declaration := prm_child(t, node, .declaration)
	comments := w.comments([node])
	if declaration >= 0 && t.typ(declaration) == .identifier {
		name := prm_name(t, declaration)
		w.add_binding('default', name, false, comments)
	} else {
		w.add(importx.OwnExport{
			name:     'default'
			kind:     ix_declaration_kind(t, declaration)
			comments: comments
		})
	}
	if w.default_name == none {
		w.default_name = ix_default_export_name(t, declaration)
	}
}

// add_binding exports a name of the module: `export { local as name }`.
fn (mut w IxModuleWalk) add_binding(name string, local string, type_only bool, comments []importx.DocComment) {
	binding := w.bindings[local] or { IxBinding{} }
	target := w.namespaces[local] or { '' }
	w.add(importx.OwnExport{
		name:      name.clone()
		namespace: local in w.namespaces
		target:    target.clone()
		kind:      binding.kind
		type_only: type_only || binding.type_only
		alias:     binding.alias
		comments:  comments
	})
}

// export_all ports handleExportAll.
fn (mut w IxModuleWalk) export_all(node int) {
	t := &w.source.t
	type_only := t.string_of(node, .export_kind) or { '' } == 'type'
	source := prm_child(t, node, .source)
	specifier := ix_string(t, source) or { return }.clone()
	w.declaration(source, type_only, false, none)
	exported := prm_child(t, node, .exported)
	if exported >= 0 {
		name := ix_value(t, exported).clone()
		w.namespaces[name] = specifier
		w.add(importx.OwnExport{
			name:      name
			namespace: true
			target:    specifier
			type_only: type_only
		})
		return
	}
	w.star_exports << importx.StarExport{
		specifier: specifier
		type_only: type_only
	}
}

// export_named ports handleExportNamed.
fn (mut w IxModuleWalk) export_named(node int) {
	t := &w.source.t
	w.edge(node)
	declaration := prm_child(t, node, .declaration)
	if declaration >= 0 {
		match t.typ(declaration) {
			.function_declaration, .class_declaration, .ts_declare_function, .ts_enum_declaration,
			.ts_type_alias_declaration, .ts_interface_declaration, .ts_module_declaration {
				id := prm_child(t, declaration, .id)
				if id >= 0 && t.typ(id) == .identifier {
					w.add(importx.OwnExport{
						name:     prm_name(t, id).clone()
						kind:     ix_declaration_kind(t, declaration)
						comments: w.comments([node])
					})
				}
			}
			.variable_declaration {
				for declarator in t.list(declaration, .declarations) or { []int{} } {
					comments := w.comments([declarator, node])
					for id in ix_pattern_names(t, prm_child(t, declarator, .id)) {
						w.add(importx.OwnExport{
							name:     prm_name(t, id).clone()
							comments: comments
						})
					}
				}
			}
			.ts_import_equals_declaration {
				// What the name stands for is not followed, so it is a value, unless it is a
				// `export import type A = require('./a')`.
				type_only := ix_is_type_import(t, declaration)
				w.add(importx.OwnExport{
					name:      prm_name(t, prm_child(t, declaration, .id)).clone()
					kind:      if type_only {
						importx.ExportKind.type
					} else {
						importx.ExportKind.value
					}
					type_only: type_only
					comments:  w.comments([node])
				})
			}
			else {}
		}
	}
	source := ix_string(t, prm_child(t, node, .source))
	statement_type := t.string_of(node, .export_kind) or { '' } == 'type'
	for specifier in t.list(node, .specifiers) or { []int{} } {
		exported := ix_value(t, prm_child(t, specifier, .exported)).clone()
		local := ix_value(t, prm_child(t, specifier, .local)).clone()
		type_only := statement_type || t.string_of(specifier, .export_kind) or { '' } == 'type'
		if from := source {
			reexport := importx.Reexport{
				name:      exported
				local:     local
				specifier: from.clone()
				type_only: type_only
			}
			if at := w.named_at[exported] {
				w.reexports[at] = reexport
			} else {
				w.named_at[exported] = w.reexports.len
				w.reexports << reexport
			}
			continue
		}
		w.add_binding(exported, local, type_only, [])
		if exported == 'default' && w.default_name == none {
			w.default_name = importx.DefaultName{
				name: local
			}
		}
	}
}

// export_assignment ports handleTsExportAssignment: `export = X`.
fn (mut w IxModuleWalk) export_assignment(node int, body []int) {
	t := &w.source.t
	expression := prm_child(t, node, .expression)
	mut name := prm_name(t, expression)
	if name == '' {
		name = prm_name(t, prm_child(t, expression, .id))
	}
	mut declarations := []int{}
	if name != '' {
		for statement in body {
			match t.typ(statement) {
				.variable_declaration {
					if (t.list(statement, .declarations) or { []int{} }).any(prm_name(t, prm_child(t,
						it, .id)) == name) {
						declarations << statement
					}
				}
				.class_declaration, .ts_declare_function, .ts_enum_declaration,
				.ts_type_alias_declaration, .ts_interface_declaration, .ts_module_declaration {
					mut id := prm_child(t, statement, .id)
					for id >= 0 && t.typ(id) == .ts_qualified_name {
						id = prm_child(t, id, .left)
					}
					if id >= 0 && prm_name(t, id) == name {
						declarations << statement
					}
				}
				else {}
			}
		}
	}
	if declarations.len == 0 {
		w.add(importx.OwnExport{
			name:     'default'
			comments: w.comments([node])
		})
		return
	}
	if w.interop && 'default' !in w.own_index
		&& declarations.any(t.typ(it) == .ts_module_declaration) {
		w.add(importx.OwnExport{
			name: 'default'
		})
	}
	for declaration in declarations {
		if t.typ(declaration) == .ts_module_declaration {
			w.namespace_members(declaration)
		} else {
			w.add(importx.OwnExport{
				name:     'default'
				kind:     ix_declaration_kind(t, declaration)
				comments: w.comments([declaration])
			})
		}
	}
}

// namespace_members ports inferNamespaceMembers.
fn (mut w IxModuleWalk) namespace_members(declaration int) {
	t := &w.source.t
	block := prm_child(t, declaration, .body)
	mut id := prm_child(t, declaration, .id)
	if t.typ(id) == .ts_qualified_name {
		for t.typ(prm_child(t, id, .left)) == .ts_qualified_name {
			id = prm_child(t, id, .left)
		}
		w.add(importx.OwnExport{
			name:     prm_name(t, prm_child(t, id, .right)).clone()
			inferred: true
			comments: w.comments([block])
		})
		return
	}
	if block < 0 {
		return
	}
	if t.string_of(declaration, .kind) or { '' } == 'namespace' {
		w.add(importx.OwnExport{
			name:     prm_name(t, id).clone()
			inferred: true
			comments: w.comments([block])
		})
	}
	for statement in ix_body(t, block) {
		inner := if t.typ(statement) == .export_named_declaration {
			prm_child(t, statement, .declaration)
		} else {
			statement
		}
		if inner < 0 {
			continue
		}
		if t.typ(inner) == .variable_declaration {
			comments := w.comments([declaration, inner, statement])
			for declarator in t.list(inner, .declarations) or { []int{} } {
				for name in ix_pattern_names(t, prm_child(t, declarator, .id)) {
					w.add(importx.OwnExport{
						name:     prm_name(t, name).clone()
						inferred: true
						comments: comments
					})
				}
			}
			continue
		}
		name := prm_child(t, inner, .id)
		if name >= 0 && t.typ(name) == .identifier {
			w.add(importx.OwnExport{
				name:     prm_name(t, name).clone()
				inferred: true
				kind:     ix_declaration_kind(t, inner)
				comments: w.comments([statement])
			})
		}
	}
}

// add ports addOwnExport: a name declared twice is one export of both kinds.
fn (mut w IxModuleWalk) add(export importx.OwnExport) {
	at := w.own_index[export.name] or {
		w.own_index[export.name] = w.own_exports.len
		w.own_exports << export
		return
	}
	previous := w.own_exports[at]
	mut kind := importx.ExportKind.both
	if previous.alias == none && export.alias == none {
		// What each statement adds; nothing for a value exported as a type.
		a := ix_contribution(previous)
		b := ix_contribution(export)
		if first := a {
			kind = if second := b { ix_union_kind(first, second) } else { first }
		} else {
			kind = b or { importx.ExportKind.value }
		}
	}
	w.own_exports[at] = importx.OwnExport{
		...export
		type_only: false
		alias:     none
		kind:      kind
	}
}

// ix_contribution ports contribution.
fn ix_contribution(export importx.OwnExport) ?importx.ExportKind {
	if !export.type_only {
		return export.kind
	}
	return if export.kind == .value { none } else { importx.ExportKind.type }
}

fn ix_union_kind(a importx.ExportKind, b importx.ExportKind) importx.ExportKind {
	return if a == b { a } else { importx.ExportKind.both }
}

// ix_declaration_kind ports declarationKind.
fn ix_declaration_kind(t &estree.EsTree, node int) importx.ExportKind {
	if node < 0 {
		return .value
	}
	return match t.typ(node) {
		.ts_type_alias_declaration, .ts_interface_declaration { .type }
		.class_declaration, .ts_enum_declaration { .both }
		else { .value }
	}
}

// ix_module_bindings ports collectBindings.
fn ix_module_bindings(t &estree.EsTree, body []int) map[string]IxBinding {
	mut out := map[string]IxBinding{}
	for node in body {
		if t.typ(node) == .import_declaration {
			statement_type := t.string_of(node, .import_kind) or { '' } == 'type'
			for specifier in t.list(node, .specifiers) or { []int{} } {
				type_only := statement_type || t.string_of(specifier, .import_kind) or { '' } == 'type'
				name := prm_name(t, prm_child(t, specifier, .local)).clone()
				out[name] = if t.typ(specifier) == .import_namespace_specifier {
					IxBinding{
						type_only: type_only
					}
				} else {
					IxBinding{
						alias: importx.ImportAlias{
							local:     if t.typ(specifier) == .import_default_specifier {
								'default'
							} else {
								ix_value(t, prm_child(t, specifier, .imported)).clone()
							}
							specifier: ix_source_value(t, node).clone()
							type_only: type_only
						}
					}
				}
			}
			continue
		}
		if t.typ(node) == .ts_import_equals_declaration {
			out[prm_name(t, prm_child(t, node, .id)).clone()] = IxBinding{
				type_only: t.string_of(node, .import_kind) or { '' } == 'type'
			}
			continue
		}
		declaration := if t.typ(node) in [.export_named_declaration, .export_default_declaration] {
			prm_child(t, node, .declaration)
		} else {
			node
		}
		if declaration < 0 || t.typ(declaration) in [.class_expression, .function_expression] {
			continue
		}
		if t.typ(declaration) == .variable_declaration {
			for declarator in t.list(declaration, .declarations) or { []int{} } {
				for id in ix_pattern_names(t, prm_child(t, declarator, .id)) {
					ix_declare(mut out, prm_name(t, id), .value)
				}
			}
			continue
		}
		id := prm_child(t, declaration, .id)
		if id >= 0 && t.typ(id) == .identifier {
			ix_declare(mut out, prm_name(t, id), ix_declaration_kind(t, declaration))
		}
	}
	return out
}

fn ix_declare(mut bindings map[string]IxBinding, name string, kind importx.ExportKind) {
	known := bindings[name] or {
		bindings[name.clone()] = IxBinding{
			kind: kind
		}
		return
	}
	bindings[name] = IxBinding{
		kind: ix_union_kind(known.kind, kind)
	}
}

// ix_pattern_names ports recursivePatternCapture: the identifiers a pattern binds.
fn ix_pattern_names(t &estree.EsTree, node int) []int {
	mut out := []int{}
	ix_collect_pattern_names(t, node, mut out)
	return out
}

fn ix_collect_pattern_names(t &estree.EsTree, node int, mut out []int) {
	if node < 0 {
		return
	}
	match t.typ(node) {
		.identifier {
			out << node
		}
		.object_pattern {
			for property in t.list(node, .properties) or { []int{} } {
				ix_collect_pattern_names(t, prm_child(t, property, if t.typ(property) == .rest_element {
					estree.Key.argument
				} else {
					estree.Key.value
				}), mut out)
			}
		}
		.array_pattern {
			for element in t.list(node, .elements) or { []int{} } {
				if element < 0 {
					continue
				}
				ix_collect_pattern_names(t, if t.typ(element) == .rest_element {
					prm_child(t, element, .argument)
				} else {
					element
				}, mut out)
			}
		}
		.assignment_pattern {
			ix_collect_pattern_names(t, prm_child(t, node, .left), mut out)
		}
		else {}
	}
}

// ix_default_export_name ports resolveDefaultName.
fn ix_default_export_name(t &estree.EsTree, node int) ?importx.DefaultName {
	if node < 0 {
		return none
	}
	match t.typ(node) {
		.assignment_expression {
			left := prm_child(t, node, .left)
			if left < 0 || t.typ(left) != .identifier {
				return none
			}
			return importx.DefaultName{prm_name(t, left).clone(), true}
		}
		.call_expression {
			args := t.list(node, .arguments) or { return none }
			return if args.len > 0 { ix_default_export_name(t, args[0]) } else { none }
		}
		.class_declaration, .function_declaration {
			id := prm_child(t, node, .id)
			return if id < 0 {
				none
			} else {
				importx.DefaultName{prm_name(t, id).clone(), false}
			}
		}
		.identifier {
			return importx.DefaultName{prm_name(t, node).clone(), true}
		}
		else {
			return none
		}
	}
}

// comments ports captureDoc: the comments right before the first of the nodes that has some.
fn (w &IxModuleWalk) comments(nodes []int) []importx.DocComment {
	if !w.marked {
		return []
	}
	for node in nodes {
		if node < 0 {
			continue
		}
		found := w.comments_before(w.source.t.nodes[node].start)
		if found.len > 0 {
			return found
		}
	}
	return []
}

// comments_before ports getCommentsBefore: no token is between them and the offset.
fn (w &IxModuleWalk) comments_before(offset int) []importx.DocComment {
	all := w.source.comments
	mut lo, mut hi := 0, all.len
	for lo < hi {
		mid := (lo + hi) / 2
		if all[mid][1] <= offset {
			lo = mid + 1
		} else {
			hi = mid
		}
	}
	mut out := []importx.DocComment{}
	mut end := offset
	for i := lo - 1; i >= 0; i-- {
		if importx.trim(w.source.src[all[i][1]..end]) != '' {
			break
		}
		out << w.comment(all[i])
		end = all[i][0]
	}
	out.reverse_in_place()
	return out
}

fn (w &IxModuleWalk) comment(range [2]int) importx.DocComment {
	text := w.source.src[range[0]..range[1]]
	return if text.starts_with('/*') {
		importx.DocComment{true, text[2..text.len - 2].clone()}
	} else {
		importx.DocComment{false, text[2..].clone()}
	}
}

// module_comment ports collectModuleDoc: the first block comment with `@module`.
fn (w &IxModuleWalk) module_comment() ?importx.DocComment {
	if !w.marked {
		return none
	}
	for range in w.source.comments {
		comment := w.comment(range)
		if comment.block && importx.doc_tags(comment.text).any(it.tag == 'module') {
			return comment
		}
	}
	return none
}

// vue_syntax_problem is the error vue-eslint-parser gives for a .vue file whose script TypeScript's
// parser or typescript-estree rejects: none when there is none in the code.
fn vue_syntax_problem(doc &vue.Document) ?SyntaxProblem {
	if doc.crash != '' {
		// What a template tokenizer throws has no location.
		return SyntaxProblem{
			message: doc.crash
			column:  -1
		}
	}
	s := &doc.script
	code := if s.setup_error { s.codes.last() } else { s.code }
	// The pre-pass reads with the template's dialect, the script with its own (vue.Options).
	jsx := if s.setup_error { doc.options.fragment_jsx } else { s.jsx }
	diagnostics := tsgo.syntax_errors(code, jsx)
	if diagnostics.len == 0 {
		return none
	}
	loc := if s.setup_error {
		doc.loc(s.setup_start + offsets.byte_offset(code, diagnostics[0].pos))
	} else {
		doc.error_loc(diagnostics[0].pos)
	}
	return SyntaxProblem{diagnostics[0].text, loc.line, loc.column}
}

// svelte_syntax_problem is the error svelte-eslint-parser gives for a file it rejects: a compiler error
// or one of the converter at its offset of the file; an error of the script is the first of
// typescript-estree for the pre-virtual code (tsgo.syntax_errors), in that code's lines, or the
// file's when that code has line breaks the file does not have (fixErrorLocation).
fn svelte_syntax_problem(doc &svelte.Document) ?SyntaxProblem {
	e := doc.error?
	if !e.ts_message {
		if e.index < 0 {
			// An error of the compiler without a place: ESLint has no line for it.
			return SyntaxProblem{e.message, 0, 0}
		}
		loc := doc.loc(e.index)
		return SyntaxProblem{e.message, loc.line, loc.column}
	}
	diagnostics := tsgo.syntax_errors(doc.pre_u16, doc.options.jsx && !doc.virtual_error)
	if diagnostics.len > 0 {
		if doc.inserted_line_breaks && diagnostics[0].pos <= doc.utf16(doc.src.len) {
			loc := doc.loc(doc.byte_offset(diagnostics[0].pos))
			return SyntaxProblem{diagnostics[0].text, loc.line, loc.column}
		}
		line, column := ts_line_and_character(doc.pre_u16, diagnostics[0].pos)
		return SyntaxProblem{diagnostics[0].text, line, column}
	}
	line, column := ts_line_and_character(doc.pre_u16, offsets.utf16_offsets(doc.pre, [
		if e.pre_index >= 0 { e.pre_index } else { 0 },
	])[0])
	return SyntaxProblem{e.message, line, column}
}
