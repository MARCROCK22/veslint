module rules

import estree
import globs
import jsregexp
import treesitter { Ident }

// What the rules of eslint-plugin-import-x 4.20.1 share (src/utils), on the ESTree (prefix ix_).

// ix_source_type ports sourceType(context): the sourceType of the parser options or, without it, of
// the language options.
fn (c &Checker) ix_source_type() string {
	return if c.language.parser_source_type != '' {
		c.language.parser_source_type
	} else {
		c.language.source_type
	}
}

// ix_value ports getValue: the name of an Identifier or the value of a string.
fn ix_value(t &estree.EsTree, node int) string {
	if node < 0 {
		return ''
	}
	if name := t.string_of(node, .name) {
		return name
	}
	return ix_string(t, node) or { '' }
}

// ix_string is the value of a Literal that is a string.
fn ix_string(t &estree.EsTree, node int) ?string {
	if node < 0 || t.typ(node) != .literal {
		return none
	}
	value := t.get(node, .value)
	if value is string {
		return value
	}
	return none
}

// ix_source_value is `node.source.value` of an import or export declaration ('' without a source).
fn ix_source_value(t &estree.EsTree, node int) string {
	return ix_string(t, prm_child(t, node, .source)) or { '' }
}

// ix_body is the list of statements of a Program or of a TSModuleBlock.
fn ix_body(t &estree.EsTree, node int) []int {
	return t.list(node, .body) or { []int{} }
}

// ix_program_body is the list of statements of the Program: the ones of a .svelte file's script are in
// a SvelteScriptElement for ESLint, and its Program has none.
fn (c &Checker) ix_program_body(t &estree.EsTree) []int {
	return if c.is_svelte() { []int{} } else { ix_body(t, t.root) }
}

// ix_program_position is the place of the Program, which is all of a .svelte file.
fn (c &Checker) ix_program_position(t &estree.EsTree) Ident {
	return if c.is_svelte() {
		c.position_range(0, c.svelte.doc.src.len)
	} else {
		c.es_tree_position(t, t.root)
	}
}

// ix_nodes are the nodes of some types a rule's listeners get, in the order of ESLint's traversal.
fn ix_nodes(t &estree.EsTree, types []estree.NodeType) []int {
	mut out := []int{}
	for node in 0 .. t.nodes.len {
		if t.typ(node) in types && t.visits(node) {
			out << node
		}
	}
	out.sort_with_compare(fn [t] (a &int, b &int) int {
		x := t.nodes[*a]
		y := t.nodes[*b]
		if x.start != y.start {
			return x.start - y.start
		}
		return if x.end != y.end { y.end - x.end } else { *a - *b }
	})
	return out
}

// IxSource is a module a file names: the text (`source`, a string literal) and the node that names it
// (`importer`: a declaration, a call, an ImportExpression or, in AMD, the text itself).
struct IxSource {
	source   int
	importer int
	value    string
	kind     IxSourceKind
}

enum IxSourceKind {
	esmodule      // import, export from, import()
	import_equals // import x = require('y'), of both worlds
	commonjs      // require('x')
	amd           // require(['x'], …), define(['x'], …)
}

// IxVisitorOptions are the options of moduleVisitor (src/utils/module-visitor.ts).
struct IxVisitorOptions {
	esmodule bool = true
	commonjs bool
	amd      bool
	ignore   []jsregexp.JsRegex
}

// IxFile is what the rules share about the file being linted.
struct IxFile {
mut:
	has_sources bool
	sources     []IxSource
}

// ix_file_sources are all the modules the file names, in the order of ESLint's traversal (per file).
fn (mut c Checker) ix_file_sources(t &estree.EsTree) []IxSource {
	if c.ix_file.has_sources {
		return c.ix_file.sources
	}
	mut out := []IxSource{}
	for node in ix_nodes(t, [.import_declaration, .export_named_declaration, .export_all_declaration,
		.import_expression, .ts_import_equals_declaration, .call_expression]) {
		match t.typ(node) {
			.import_declaration, .export_named_declaration, .export_all_declaration,
			.import_expression {
				source := prm_child(t, node, .source)
				if value := ix_string(t, source) {
					out << IxSource{source, node, value, .esmodule}
				}
			}
			.ts_import_equals_declaration {
				reference := prm_child(t, node, .module_reference)
				if reference >= 0 && t.typ(reference) == .ts_external_module_reference {
					source := prm_child(t, reference, .expression)
					if value := ix_string(t, source) {
						out << IxSource{source, node, value, .import_equals}
					}
				}
			}
			else {
				callee := prm_child(t, node, .callee)
				if callee < 0 || t.typ(callee) != .identifier {
					continue
				}
				name := prm_name(t, callee)
				args := t.list(node, .arguments) or { continue }
				if name == 'require' && args.len == 1 {
					if value := ix_string(t, args[0]) {
						out << IxSource{args[0], node, value, .commonjs}
					}
				}
				if name in ['require', 'define'] && args.len == 2
					&& t.typ(args[0]) == .array_expression {
					for element in t.list(args[0], .elements) or { []int{} } {
						value := ix_string(t, element) or { continue }
						// Magic modules of RequireJS.
						if value !in ['require', 'exports'] {
							out << IxSource{element, element, value, .amd}
						}
					}
				}
			}
		}
	}
	c.ix_file.sources = out
	c.ix_file.has_sources = true
	return out
}

// ix_sources ports moduleVisitor: the modules of the file the options let through.
fn (mut c Checker) ix_sources(t &estree.EsTree, options IxVisitorOptions) []IxSource {
	mut out := []IxSource{}
	for source in c.ix_file_sources(t) {
		visited := match source.kind {
			.esmodule { options.esmodule }
			.import_equals { options.esmodule || options.commonjs }
			.commonjs { options.commonjs }
			.amd { options.amd }
		}
		if !visited {
			continue
		}
		if options.ignore.len > 0 {
			units := utf16_units(source.value)
			if options.ignore.any(it.test(units) or { false }) {
				continue
			}
		}
		out << source
	}
	return out
}

// ix_is_static_require ports isStaticRequire: `require('x')`.
fn ix_is_static_require(t &estree.EsTree, node int) bool {
	if node < 0 || t.typ(node) != .call_expression {
		return false
	}
	callee := prm_child(t, node, .callee)
	if callee < 0 || t.typ(callee) != .identifier || prm_name(t, callee) != 'require' {
		return false
	}
	args := t.list(node, .arguments) or { return false }
	if args.len != 1 {
		return false
	}
	_ := ix_string(t, args[0]) or { return false }
	return true
}

// ix_line is the line of an offset (loc.line).
fn ix_line(t &estree.EsTree, offset int) int {
	line, _ := t.line_column(offset)
	return line
}

// ix_trailing_comments ports getTrailingComments: the comments that start on the line where the code
// before `end` ends, and those on the line where one of them ends.
fn ix_trailing_comments(t &estree.EsTree, tokens &SourceTokens, end int) []SourceToken {
	mut out := []SourceToken{}
	mut last := end
	for {
		next := tokens.after(last, true) or { break }
		if !next.is_comment() || ix_line(t, next.start) != ix_line(t, last) {
			break
		}
		out << next
		last = next.end
	}
	return out
}

// IxPattern is toRegExp of prefer-namespace-import: the regular expression of a `/re/flags` text, with
// the memory of its `lastIndex`, or a text that only matches itself.
struct IxPattern {
	exact    string
	is_regex bool
	regex    jsregexp.JsRegex
	global   bool
	sticky   bool
mut:
	last_index int
}

fn ix_pattern(text string) !IxPattern {
	source, flags := svrx_parts(text) or {
		return IxPattern{
			exact: text
		}
	}
	return IxPattern{
		is_regex: true
		regex:    jsregexp.js_regex_new(source, flags.replace('g', '').replace('y', '').replace('d',
			'').replace('v', 'u'))!
		global:   flags.contains('g')
		sticky:   flags.contains('y')
	}
}

fn (mut p IxPattern) test(text string) bool {
	if !p.is_regex {
		return text == p.exact
	}
	units := utf16_units(text)
	if !p.global && !p.sticky {
		return p.regex.test(units) or { false }
	}
	if p.last_index > units.len {
		p.last_index = 0
		return false
	}
	found, start, end, _ := p.regex.exec(units, p.last_index) or { false, 0, 0, []int{} }
	if !found || (p.sticky && start != p.last_index) {
		p.last_index = 0
		return false
	}
	p.last_index = end
	return true
}

// ix_minimatch is minimatch(path, pattern, options), with each pattern of the options compiled once.
fn (mut c Checker) ix_minimatch(path string, pattern string, options globs.MinimatchOptions) !bool {
	mut bits := 0
	for i, option in [options.dot, options.match_base, options.nocomment, options.nonegate,
		options.flip_negate, options.nobrace, options.noglobstar, options.noext, options.nocase,
		options.partial, options.preserve_multiple_slashes, options.windows_paths_no_escape] {
		if option {
			bits |= 1 << i
		}
	}
	key := '${bits} ${pattern}'
	if matcher := c.ix_globs[key] {
		return matcher.matches(path)
	}
	matcher := globs.new_minimatch(pattern, options)!
	c.ix_globs[key] = matcher
	return matcher.matches(path)
}
