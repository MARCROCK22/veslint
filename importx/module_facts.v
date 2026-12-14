module importx

// What eslint-plugin-import-x knows of a module (src/core): what its text says, before any other
// module is looked for. The facts of a file are the same for every file that imports it, and are not
// changed once made, so that the threads share them (FactsStore).

// ModuleFormat is whether the text is an ES module for sure (`Module`), or may be one.
pub enum ModuleFormat as u8 {
	ambiguous
	es_module
}

// ExportKind is what a name is: the plugin has no word for a value, here the first.
pub enum ExportKind as u8 {
	value
	type
	both
}

// ImportAlias is where an exported binding was imported from.
pub struct ImportAlias {
pub:
	local     string
	specifier string
	type_only bool
}

// DocComment is a comment before a declaration.
pub struct DocComment {
pub:
	block bool
	text  string
}

// OwnExport is a name the module itself exports (AstOwnExport).
pub struct OwnExport {
pub:
	name string
	// namespace: the name is the namespace of the module `target` names.
	namespace bool
	target    string
	inferred  bool
	kind      ExportKind
	type_only bool
	alias     ?ImportAlias
	// The comments before the declaration, of the modules that mention a deprecation.
	comments []DocComment
}

// Reexport is `export { local as name } from 'specifier'`.
pub struct Reexport {
pub:
	name      string
	local     string
	specifier string
	type_only bool
}

// StarExport is `export * from 'specifier'`.
pub struct StarExport {
pub:
	specifier string
	type_only bool
}

// Imported is what a declaration imports.
pub struct Imported {
pub:
	names     []string
	default   bool
	namespace bool
}

// ImportDeclaration is a declaration, or an `import()`, that names another module.
pub struct ImportDeclaration {
pub:
	specifier  string
	line       int // from 1
	column     int // from 0, in UTF-16 units
	dynamic    bool
	types_only bool
	// none: the lexer, which does not tell it, read the module.
	imported ?Imported
}

// DefaultName is the name the default export has in its module (DefaultExportSourceName).
pub struct DefaultName {
pub:
	name  string
	bound bool
}

// ModuleError is the error of a module that does not parse.
pub struct ModuleError {
pub:
	message string
	line    int // -1: the error has no place
	column  int
}

// ModuleSurface counts what a module exports and declares (src/utils/barrel-file.ts).
pub struct ModuleSurface {
pub:
	exports      int
	declarations int
}

// ModuleFacts is what the text of a module says (AstModuleFacts).
@[heap]
pub struct ModuleFacts {
pub:
	format       ModuleFormat
	error        ?ModuleError
	own_exports  []OwnExport
	reexports    []Reexport
	star_exports []StarExport
	imports      []ImportDeclaration
	default_name ?DefaultName
	surface      ?ModuleSurface
	// export_count: the exports the lexer read, with the names that repeat; -1 of a module parsed.
	export_count int = -1
	// marked: the text mentions a deprecation.
	marked bool
	// The comment of the module, with `@module`.
	module_comment ?DocComment
pub mut:
	own_index      map[string]int
	reexport_index map[string]int
}

// new_facts gives the facts with the indexes of their names.
pub fn new_facts(facts ModuleFacts) &ModuleFacts {
	mut out := &ModuleFacts{
		...facts
	}
	for i, own in facts.own_exports {
		out.own_index[own.name] = i
	}
	for i, reexport in facts.reexports {
		out.reexport_index[reexport.name] = i
	}
	return out
}

// own is the export of the module itself with a name.
pub fn (f &ModuleFacts) own(name string) ?&OwnExport {
	i := f.own_index[name] or { return none }
	return unsafe { &f.own_exports[i] }
}

fn (f &ModuleFacts) reexport(name string) ?&Reexport {
	i := f.reexport_index[name] or { return none }
	return unsafe { &f.reexports[i] }
}
