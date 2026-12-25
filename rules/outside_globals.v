module rules

import treesitter
import tsgo

// What a name of the global scope is may depend on the .vue and .svelte files of the project: ESLint's
// program has the text of those it has not linted yet, whose declarations are global too
// (components.v of the command). The names a file shares that way are told here.

// symbol_flags_global are the SymbolFlags of what a name may be: a value, a type or a namespace.
pub const symbol_flags_global = symbol_flags_value | symbol_flags_type | 1920

// watch_globals makes lint_file tell the names a file shares with the components of its project
// (FileLint.globals).
pub fn (mut c Checker) watch_globals() {
	c.watches_globals = true
}

// outside_globals are the names the file takes from the global scope, and the ones it declares there
// when it is a script, that nothing declares or that something other than a declaration file does.
fn (mut c Checker) outside_globals(root C.vt_node, script bool) ![]string {
	tree := c.scope_tree(root)
	mut seen := map[string]bool{}
	for r in tree.references {
		if r.resolved < 0 || tree.variables[r.resolved].defs.len == 0 {
			seen[r.name] = true
		}
	}
	if script {
		for v in tree.variables {
			if v.defs.len > 0 && (v.scope == 0 || (v.scope == 1 && tree.scopes[1].kind == .esmodule)) {
				seen[v.name] = true
			}
		}
	}
	mut out := []string{}
	for name, _ in seen {
		if name !in ['undefined', 'arguments', 'globalThis', 'this'] && c.is_outside_global(name)! {
			out << name
		}
	}
	return out
}

fn (mut c Checker) is_outside_global(name string) !bool {
	if known := c.outside_names[name] {
		return known
	}
	symbol := c.client.resolve_name(c.snapshot, c.project, name, symbol_flags_global)!
	outside := symbol.is_null()
		|| symbol.declarations.any(!sy_is_declaration_file(tsgo.handle_path(it)))
	c.outside_names[name] = outside
	return outside
}

// is_module_text tells whether the file has an import or an export: it declares nothing global then.
fn is_module_text(root C.vt_node) bool {
	return treesitter.named_children(root).any(treesitter.node_kind(it) in [
		'import_statement',
		'export_statement',
	])
}
