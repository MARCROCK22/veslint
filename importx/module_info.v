module importx

import json2

// What a rule asks of other modules: a port of ModuleInfo, of resolve-exports.ts and of
// module-exports.ts (src/core). A ModuleGraph belongs to one thread, as its Resolver.

// GraphSettings is what the linted file says of how the modules are read, besides the settings.
pub struct GraphSettings {
pub:
	parser ParserKind // the parser of the configuration
	// no_parse: that parser only has parseForESLint, as the one the typescript-eslint package exports.
	no_parse bool
	jsx      bool
	// Where the tsconfig is looked for: the paths of `parserOptions.project` (the linted file for
	// `true`), or its tsconfigRootDir or the current directory.
	tsconfigs []string
}

// ModuleGraph has the modules read with some settings.
@[heap]
pub struct ModuleGraph {
	key       string // the settings the modules are read with
	reading   ModuleReading
	parser    ParserKind
	parsers   map[string]ParserKind // of the extensions with a parser of their own
	docstyles []string
	resolver  &Resolver
	store     &FactsStore
mut:
	infos map[string]&ModuleInfo
	// The paths by a number, for what walks many modules (no-cycle).
	numbers map[string]int
	places  []GraphPlace
	// The file being linted, from where the resolvers are loaded.
	context_file string
}

// GraphPlace is a module by its number, with the numbers of the ones it imports.
struct GraphPlace {
	path string
mut:
	looked bool
	links  []GraphLink
}

// GraphLink is one of the modules another one imports.
pub struct GraphLink {
pub:
	number       int
	declarations []&ImportDeclaration
}

// number is the number of a path.
pub fn (mut g ModuleGraph) number(path string) int {
	if known := g.numbers[path] {
		return known
	}
	at := g.places.len
	g.numbers[path] = at
	g.places << GraphPlace{
		path: path
	}
	return at
}

// count is how many paths have a number.
pub fn (g &ModuleGraph) count() int {
	return g.places.len
}

// links are the modules the one with a number imports, none of them when it cannot be read.
pub fn (mut g ModuleGraph) links(number int) []GraphLink {
	if g.places[number].looked {
		return g.places[number].links
	}
	mut out := []GraphLink{}
	if found := g.get(g.places[number].path) {
		mut info := unsafe { found }
		for edge in info.imports() {
			out << GraphLink{
				number:       g.number(edge.path)
				declarations: edge.declarations
			}
		}
	}
	g.places[number].links = out
	g.places[number].looked = true
	return out
}

fn new_graph(key string, settings map[string]json2.Any, given GraphSettings, resolver &Resolver, store &FactsStore, interop bool) &ModuleGraph {
	mut styles := texts_of(settings['import-x/docstyle'] or { json2.Any([]json2.Any{}) })
	if 'import-x/docstyle' !in settings {
		styles = ['jsdoc']
	}
	return &ModuleGraph{
		key:       key
		reading:   ModuleReading{
			jsx:      given.jsx
			no_parse: given.no_parse
			interop:  interop
			tomdoc:   'tomdoc' in styles
		}
		parser:    given.parser
		parsers:   alternate_parsers(settings)
		docstyles: styles
		resolver:  resolver
		store:     store
	}
}

// parser_kind is the parser a name or a path of `import-x/parsers` is.
pub fn parser_kind(name string) ParserKind {
	text := name.replace('\\', '/')
	for known, kind in {
		'@typescript-eslint/parser': ParserKind.typescript
		'typescript-eslint/parser':  ParserKind.typescript
		'@typescript-eslint+parser': ParserKind.typescript
		'vue-eslint-parser':         ParserKind.vue
		'svelte-eslint-parser':      ParserKind.svelte
	} {
		if text == known || text.contains('/${known}') || text.starts_with('${known}/') {
			return kind
		}
	}
	return .other
}

// alternate_parsers ports getNextParsers and getAlternateParserPath: the first parser of
// `import-x/parsers` with an extension, and before it the last one of `import-x/parsers-next`.
fn alternate_parsers(settings map[string]json2.Any) map[string]ParserKind {
	mut out := map[string]ParserKind{}
	parsers := settings['import-x/parsers'] or { json2.Any('') }
	if parsers is map[string]json2.Any {
		for name, list in parsers {
			for extension in texts_of(list) {
				if extension !in out {
					out[extension] = parser_kind(name)
				}
			}
		}
	}
	next := settings['import-x/parsers-next'] or { json2.Any('') }
	if next is []json2.Any {
		for item in next {
			if item is map[string]json2.Any {
				parser := item['parser'] or { json2.Any('') }
				mut name := ''
				if parser is map[string]json2.Any {
					name = text_of(object_of(parser['meta'] or { json2.Any('') })['name'] or {
						json2.Any('')
					})
				}
				for extension in texts_of(item['extensions'] or { json2.Any('') }) {
					out[if extension.starts_with('.') { extension } else { '.' + extension }] = parser_kind(name)
				}
			}
		}
	}
	return out
}

// Star is a StarExport whose module was found.
struct Star {
	path      string
	type_only bool
}

// ImportEdge is a module another one imports, with the declarations that do (ModuleInfoImport).
pub struct ImportEdge {
pub:
	path string
pub mut:
	declarations []&ImportDeclaration
}

// ModuleInfo is a module that was read.
@[heap]
pub struct ModuleInfo {
pub:
	path  string
	facts &ModuleFacts
mut:
	graph       &ModuleGraph
	parsed      bool // the facts come from a parser and not from the lexer
	synthesized &OwnExport = unsafe { nil } // the default of `esModuleInterop`
	paths       map[string]?string
	stars       ?[]Star
	edges       ?[]ImportEdge
	has_exports ?bool
	has         map[string]bool
	found       map[string]Declared
	kinds       map[string]KindAnswer
	deep        map[string]DeepExport
	names       ?[]string
	twin        &ModuleInfo = unsafe { nil }
	twin_made   bool
}

// Answer is what a module says of a name: the plugin's `undefined`, `null` (it exports it from a
// module that cannot be read) and the export.
pub enum Answer as u8 {
	missing
	unread
	found
}

// Declared is the module that declares an export and its name there (DeclaredExport).
pub struct Declared {
pub:
	answer Answer
	module &ModuleInfo = unsafe { nil }
	local  string
	meta   &OwnExport = unsafe { nil }
}

// KindAnswer is a kind, or the plugin's `null` and `undefined`.
pub struct KindAnswer {
pub:
	answer Answer
	kind   ExportKind
}

// DeepExport is whether a name resolves, and the modules on the way to it.
pub struct DeepExport {
pub:
	found bool
pub mut:
	path []string
}

// get ports ModuleInfo.get for a path the linted file's import resolved to: none for what is not a
// module that can be read.
pub fn (mut g ModuleGraph) get(path string) ?&ModuleInfo {
	if path == '' {
		return none
	}
	if known := g.infos[path] {
		return if known == unsafe { nil } { none } else { known }
	}
	mut made := unsafe { &ModuleInfo(nil) }
	if g.resolver.has_valid_extension(path) && !g.resolver.ignores(path, true) {
		extension := extname(path)
		alternate := extension in g.parsers
		mut store := g.store
		facts := store.facts(path, g.parsers[extension] or { g.parser }, alternate, false, g.reading)
		if facts != unsafe { nil } {
			made = g.info(path, facts, facts.export_count < 0)
		}
	}
	g.infos[path] = made
	return if made == unsafe { nil } { none } else { made }
}

// linted is a file of the run as ESLint reads it, which the settings of the plugin do not change.
fn (mut g ModuleGraph) linted(path string) ?&ModuleInfo {
	mut store := g.store
	facts := store.facts(path, g.parsers[extname(path)] or { g.parser }, false, false, g.reading)
	return if facts == unsafe { nil } { none } else { g.info(path, facts, facts.export_count < 0) }
}

fn (mut g ModuleGraph) info(path string, facts &ModuleFacts, parsed bool) &ModuleInfo {
	return &ModuleInfo{
		path:        path
		facts:       facts
		graph:       g
		parsed:      parsed
		synthesized: if g.reading.interop && facts.own_exports.len > 0
			&& 'default' !in facts.own_index {
			&OwnExport{
				name: 'default'
			}
		} else {
			unsafe { &OwnExport(nil) }
		}
	}
}

// path_of is the path of a module this one names, none when it is not found or has none.
fn (mut m ModuleInfo) path_of(specifier string) ?string {
	if specifier in m.paths {
		return m.paths[specifier] or { return none }
	}
	mut resolver := m.graph.resolver
	found := resolver.resolve(specifier, m.path, m.graph.context_file) or { Resolved{} }
	path := if found.path == '' { ?string(none) } else { ?string(found.path) }
	m.paths[specifier] = path
	return path
}

fn (mut m ModuleInfo) target(specifier string) ?&ModuleInfo {
	return m.graph.get(m.path_of(specifier)?)
}

fn (mut m ModuleInfo) star_list() []Star {
	if known := m.stars {
		return known
	}
	mut out := []Star{}
	for star in m.facts.star_exports {
		out << Star{
			path:      m.path_of(star.specifier) or { continue }
			type_only: star.type_only
		}
	}
	m.stars = out
	return out
}

// has_stars tells whether the module has an `export *` from a module that was found.
pub fn (mut m ModuleInfo) has_stars() bool {
	return m.star_list().len > 0
}

// own is the export of the module itself with a name.
pub fn (m &ModuleInfo) own(name string) ?&OwnExport {
	if found := m.facts.own(name) {
		return found
	}
	if name == 'default' && m.synthesized != unsafe { nil } {
		return m.synthesized
	}
	return none
}

fn (m &ModuleInfo) has_own(name string) bool {
	return name in m.facts.own_index || (name == 'default' && m.synthesized != unsafe { nil })
}

// own_names ports getOwnExportNames.
pub fn (m &ModuleInfo) own_names() []string {
	mut out := m.facts.own_exports.map(it.name)
	if m.synthesized != unsafe { nil } {
		out << 'default'
	}
	return out
}

// has_source_default ports hasSourceDefaultExport.
pub fn (m &ModuleInfo) has_source_default() bool {
	return 'default' in m.facts.own_index
}

// imports ports getImports.
pub fn (mut m ModuleInfo) imports() []ImportEdge {
	if known := m.edges {
		return known
	}
	mut out := []ImportEdge{}
	mut at := map[string]int{}
	for i in 0 .. m.facts.imports.len {
		declaration := unsafe { &m.facts.imports[i] }
		path := m.path_of(declaration.specifier) or { continue }
		if index := at[path] {
			out[index].declarations << declaration
		} else {
			at[path] = out.len
			out << ImportEdge{
				path:         path
				declarations: [declaration]
			}
		}
	}
	m.edges = out
	return out
}

// imported_module is the module of one of `imports`, none when it cannot be read.
pub fn (mut m ModuleInfo) imported_module(edge ImportEdge) ?&ModuleInfo {
	return m.graph.get(edge.path)
}

// imported ports the `imported` of a declaration, which the parser tells of a module the lexer read.
pub fn (mut m ModuleInfo) imported(declaration &ImportDeclaration) ?Imported {
	if found := declaration.imported {
		return found
	}
	if m.parsed {
		return none
	}
	mut twin := m.ast_analysis()?
	path := m.path_of(declaration.specifier) or { return none }
	for edge in twin.imports() {
		if edge.path == path {
			for other in edge.declarations {
				if other.line == declaration.line && other.column == declaration.column {
					return other.imported
				}
			}
		}
	}
	return none
}

// ast_analysis ports astAnalysis: the module as a parser reads it.
fn (mut m ModuleInfo) ast_analysis() ?&ModuleInfo {
	if m.parsed {
		return m
	}
	if !m.twin_made {
		m.twin_made = true
		mut store := m.graph.store
		extension := extname(m.path)
		facts := store.facts(m.path, m.graph.parsers[extension] or { m.graph.parser },
			extension in m.graph.parsers, true, m.graph.reading)
		if facts != unsafe { nil } {
			m.twin = m.graph.info(m.path, facts, true)
		}
	}
	return if m.twin == unsafe { nil } { none } else { m.twin }
}

// surface ports getSurface.
pub fn (mut m ModuleInfo) surface() ?ModuleSurface {
	return m.ast_analysis()?.facts.surface
}

// module_doc ports getModuleDoc: the tags of the comment of the module.
pub fn (mut m ModuleInfo) module_doc() ?[]DocTag {
	if !m.facts.marked {
		return none
	}
	comment := m.ast_analysis()?.facts.module_comment?
	return doc_tags(comment.text)
}

// export_doc ports getExportDoc: the tags of the comment of an export.
pub fn (mut m ModuleInfo) export_doc(name string) ?[]DocTag {
	mut seen := map[string]bool{}
	found := m.lookup(name, mut seen)
	if found.answer != .found {
		return none
	}
	mut declaring := found.module
	if !declaring.facts.marked {
		return none
	}
	own := declaring.ast_analysis()?.own(found.local)?
	if own.comments.len == 0 {
		return none
	}
	return doc_of(own.comments, m.graph.docstyles)
}

// has_exports ports hasExports.
pub fn (mut m ModuleInfo) exports_anything() bool {
	if known := m.has_exports {
		return known
	}
	mut seen := map[string]bool{}
	found := m.any_exports(mut seen)
	m.has_exports = found
	return found
}

fn (mut m ModuleInfo) any_exports(mut seen map[string]bool) bool {
	if m.facts.own_exports.len > 0 || m.facts.reexports.len > 0 {
		return true
	}
	if m.path in seen {
		return false
	}
	seen[m.path] = true
	for star in m.star_list() {
		mut inner := m.graph.get(star.path) or { continue }
		if inner.any_exports(mut seen) {
			return true
		}
	}
	return false
}

// has_export ports hasExport.
pub fn (mut m ModuleInfo) has_export(name string) bool {
	if known := m.has[name] {
		return known
	}
	mut seen := map[string]bool{}
	found := m.exports_name(name, mut seen)
	m.has[name] = found
	return found
}

fn (mut m ModuleInfo) exports_name(name string, mut seen map[string]bool) bool {
	if m.has_own(name) || name in m.facts.reexport_index {
		return true
	}
	if m.path in seen {
		return false
	}
	seen[m.path] = true
	if name != 'default' {
		for star in m.star_list() {
			mut inner := m.graph.get(star.path) or { continue }
			if inner.exports_name(name, mut seen) {
				return true
			}
		}
	}
	return false
}

// get_export ports getExport.
pub fn (mut m ModuleInfo) get_export(name string) Declared {
	if known := m.found[name] {
		return known
	}
	mut seen := map[string]bool{}
	found := m.lookup(name, mut seen)
	m.found[name] = found
	return found
}

// lookup ports lookupExport.
fn (mut m ModuleInfo) lookup(name string, mut seen map[string]bool) Declared {
	if own := m.own(name) {
		return Declared{
			answer: .found
			module: m
			local:  name
			meta:   own
		}
	}
	key := '${m.path}\0${name}'
	if key in seen {
		return Declared{}
	}
	seen[key] = true
	if reexport := m.facts.reexport(name) {
		mut target := m.target(reexport.specifier) or {
			return Declared{
				answer: .unread
			}
		}
		return target.lookup(reexport.local, mut seen)
	}
	if name != 'default' {
		for star in m.star_list() {
			mut inner := m.graph.get(star.path) or { continue }
			if inner.path == m.path {
				continue
			}
			found := inner.lookup(name, mut seen)
			if found.answer != .missing {
				return found
			}
		}
	}
	return Declared{}
}

// is_namespace tells whether the export has a getNamespace.
pub fn (d &Declared) is_namespace() bool {
	return d.answer == .found && d.meta.namespace
}

// namespace ports getNamespace: the module whose namespace the export is.
pub fn (d &Declared) namespace() ?&ModuleInfo {
	if !d.is_namespace() {
		return none
	}
	mut module_ := d.module
	return module_.target(d.meta.target)
}

// deep_export ports resolveDeepExport.
pub fn (mut m ModuleInfo) deep_export(name string) DeepExport {
	if known := m.deep[name] {
		return known
	}
	mut seen := map[string]bool{}
	found := m.resolve_deep(name, mut seen)
	m.deep[name] = found
	return found
}

// resolve_deep ports deepResolveExport.
fn (mut m ModuleInfo) resolve_deep(name string, mut seen map[string]bool) DeepExport {
	if m.has_own(name) {
		return DeepExport{
			found: true
			path:  [m.path]
		}
	}
	key := '${m.path}\0${name}'
	if key in seen {
		return DeepExport{
			path: [m.path]
		}
	}
	seen[key] = true
	if reexport := m.facts.reexport(name) {
		mut target := m.target(reexport.specifier) or {
			return DeepExport{
				found: true
				path:  [m.path]
			}
		}
		mut deep := target.resolve_deep(reexport.local, mut seen)
		deep.path.insert(0, m.path)
		return deep
	}
	if name != 'default' {
		for star in m.star_list() {
			mut inner := m.graph.get(star.path) or {
				return DeepExport{
					found: true
					path:  [m.path]
				}
			}
			if inner.path == m.path {
				continue
			}
			mut deep := inner.resolve_deep(name, mut seen)
			if deep.found {
				deep.path.insert(0, m.path)
				return deep
			}
		}
	}
	return DeepExport{
		path: [m.path]
	}
}

// export_names ports getExportNames.
pub fn (mut m ModuleInfo) export_names() []string {
	if known := m.names {
		return known
	}
	mut names := map[string]bool{}
	mut seen := map[string]bool{}
	m.collect_names(mut names, mut seen)
	out := names.keys()
	m.names = out
	return out
}

fn (mut m ModuleInfo) collect_names(mut names map[string]bool, mut seen map[string]bool) {
	if m.path in seen {
		return
	}
	seen[m.path] = true
	top := seen.len == 1
	for name in m.own_names() {
		if top || name != 'default' {
			names[name] = true
		}
	}
	for reexport in m.facts.reexports {
		if top || reexport.name != 'default' {
			names[reexport.name] = true
		}
	}
	for star in m.star_list() {
		mut inner := m.graph.get(star.path) or { continue }
		inner.collect_names(mut names, mut seen)
	}
}

// star_paths ports getStarExportPaths.
pub fn (mut m ModuleInfo) star_paths() []string {
	mut out := []string{}
	for star in m.star_list() {
		if inner := m.graph.get(star.path) {
			out << inner.path
		}
	}
	return out
}

// reexport_target is the module a Reexport takes its name from.
pub fn (mut m ModuleInfo) reexport_target(reexport &Reexport) ?&ModuleInfo {
	return m.target(reexport.specifier)
}

// export_kind ports getExportKind.
pub fn (mut m ModuleInfo) export_kind(name string, type_only bool) KindAnswer {
	key := if type_only { 't' + name } else { 'v' + name }
	if known := m.kinds[key] {
		return known
	}
	mut seen := map[string]bool{}
	found := m.resolve_kind(name, type_only, mut seen)
	m.kinds[key] = found
	return found
}

fn type_side(kind ExportKind) KindAnswer {
	return if kind == .value {
		KindAnswer{}
	} else {
		KindAnswer{.found, .type}
	}
}

// resolve_kind ports resolveExportKind.
fn (mut m ModuleInfo) resolve_kind(name string, only_type bool, mut seen map[string]bool) KindAnswer {
	key := '${m.path}\0${name}\0${only_type}'
	if key in seen {
		return KindAnswer{}
	}
	seen[key] = true
	if own := m.own(name) {
		type_only := only_type || own.type_only
		if alias := own.alias {
			return m.linked_kind(alias.specifier, alias.local, type_only || alias.type_only, mut seen)
		}
		return if type_only { type_side(own.kind) } else { KindAnswer{.found, own.kind} }
	}
	if reexport := m.facts.reexport(name) {
		return m.linked_kind(reexport.specifier, reexport.local, only_type || reexport.type_only, mut
			seen)
	}
	if name == 'default' {
		return KindAnswer{}
	}
	mut kind := KindAnswer{}
	for star in m.star_list() {
		mut inner := m.graph.get(star.path) or { continue }
		kind = merge_kinds(kind, inner.resolve_kind(name, only_type || star.type_only, mut seen))
	}
	return kind
}

// linked_kind ports resolveLinkedKind.
fn (mut m ModuleInfo) linked_kind(specifier string, local string, type_only bool, mut seen map[string]bool) KindAnswer {
	if found := m.target(specifier) {
		mut target := unsafe { found }
		if target.has_export(local) {
			return target.resolve_kind(local, type_only, mut seen)
		}
	}
	return if type_only {
		KindAnswer{.found, .type}
	} else {
		KindAnswer{
			answer: .unread
		}
	}
}

// merge_kinds ports mergeKinds: a kind that is not known counts as a value (ExportKind's first).
fn merge_kinds(a KindAnswer, b KindAnswer) KindAnswer {
	if a.answer == .missing || a == b {
		return b
	}
	if b.answer == .missing {
		return a
	}
	kind_a := if a.answer == .unread { ExportKind.value } else { a.kind }
	kind_b := if b.answer == .unread { ExportKind.value } else { b.kind }
	return KindAnswer{.found, if kind_a == kind_b { kind_a } else { ExportKind.both }}
}

// may_reach_unresolved_star ports mayReachUnresolvedStar: whether an `export *` that cannot be read may
// provide a name, directly or through an explicit re-export or an alias of an imported name.
fn (mut m ModuleInfo) may_reach_unresolved_star(name string, mut seen map[string]bool) bool {
	key := '${m.path}\0${name}'
	if key in seen {
		return false
	}
	seen[key] = true
	if own := m.own(name) {
		if own.type_only {
			return false
		}
		alias := own.alias or { return false }
		return m.may_reach_linked_star(alias.specifier, alias.local, alias.type_only, mut seen)
	}
	if reexport := m.facts.reexport(name) {
		return m.may_reach_linked_star(reexport.specifier, reexport.local, reexport.type_only, mut
			seen)
	}
	if name == 'default' {
		return false
	}
	for star in m.star_list() {
		if star.type_only {
			continue
		}
		mut target := m.graph.get(star.path) or { return true }
		if target.may_reach_unresolved_star(name, mut seen) {
			return true
		}
	}
	return false
}

// may_reach_linked_star ports mayReachLinkedStar.
fn (mut m ModuleInfo) may_reach_linked_star(specifier string, local string, type_only bool, mut seen map[string]bool) bool {
	if type_only {
		return false
	}
	mut target := m.target(specifier) or { return true }
	return target.may_reach_unresolved_star(local, mut seen)
}

// may_expose_value ports mayExposeValue.
pub fn (mut m ModuleInfo) may_expose_value(name string) bool {
	kind := m.export_kind(name, false)
	if kind.answer == .unread || (kind.answer == .found && kind.kind in [.value, .both]) {
		return true
	}
	mut seen := map[string]bool{}
	return m.may_reach_unresolved_star(name, mut seen)
}

// may_be_commonjs ports mayBeCommonJS.
pub fn (mut m ModuleInfo) may_be_commonjs() bool {
	if m.path.ends_with('.cjs') || m.path.ends_with('.cts') {
		return true
	}
	if m.path.ends_with('.mjs') || m.path.ends_with('.mts') {
		return false
	}
	mut resolver := m.graph.resolver
	found := resolver.manifest(m.path) or { return true }
	return text_of(found.data['type'] or { json2.Any('') }) != 'module'
}

// has_explicit_export ports hasExplicitExport.
pub fn (m &ModuleInfo) has_explicit_export(name string) bool {
	own := m.own(name) or { return false }
	return !own.inferred
}
