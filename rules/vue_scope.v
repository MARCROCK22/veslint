module rules

import treesitter { has_child_kind, named_children, node_end, node_field, node_kind, node_parent, node_start }
import vue

// What vue-eslint-parser adds to the scopes of a .vue file with a <script setup>
// (analyzeScriptSetupScope of src/script-setup/scope-analyzer.ts), before ESLint adds the globals
// of the configuration: the variables of the script the template uses get a reference (and count
// as used), and the compiler macros (`defineProps`…) and the names of the `generic` resolve to
// variables of the global scope.

const vue_compiler_macros = ['defineProps', 'defineEmits', 'defineExpose', 'withDefaults',
	'defineOptions', 'defineSlots', 'defineModel']

// VueScopeSetup is what the scope tree needs of the document.
pub struct VueScopeSetup {
pub:
	script_setup bool
	uses         []vue.TemplateUse
	generic      []string
	// custom_macros: parserOptions.vueFeatures.customMacros, resolved as the compiler macros are.
	custom_macros []string
	// The file range of the <script setup>'s content when vue-eslint-parser parses it as a block
	// after the other script (-1 otherwise): see vue_detach_setup_scopes.
	block_start int = -1
	block_end   int = -1
}

// VueSetupSpan is a range of the code of a <script setup>.
struct VueSetupSpan {
	start int
	end   int
}

fn vue_scope_setup(doc &vue.Document) VueScopeSetup {
	block_start, block_end := doc.script_setup_block()
	return VueScopeSetup{
		script_setup:  true
		uses:          doc.template_uses()
		generic:       doc.script_setup_generic_names()
		custom_macros: doc.options.custom_macros
		block_start:   block_start
		block_end:     block_end
	}
}

// vue_detach_setup_scopes ports remapScope of vue-eslint-parser's script-setup/index.ts: with a
// <script> and a <script setup>, the setup statements are parsed in a block, whose scope remapScope
// takes out of the module scope's children after moving its variables to the module scope; the
// scopes of the block itself (its functions, classes, blocks…) keep it as their upper scope and are
// no longer in the tree that goes down from the global scope (rules that walk it, as
// no-unused-vars' collectVariables or no-shadow, do not see them). veslint has no block scope: the
// scopes of the module scope inside the setup's content leave its children the same way.
fn (mut b ScopeBuilder) vue_detach_setup_scopes(setup VueScopeSetup) {
	if setup.block_start < 0 {
		return
	}
	// The block's upper scope: the module scope, or the global one of a script.
	mut upper := 0
	for child in b.tree.scopes[0].children {
		if b.tree.scopes[child].kind == .esmodule {
			upper = child
			break
		}
	}
	b.tree.scopes[upper].children = b.tree.scopes[upper].children.filter(!(b.tree.scopes[it].start >= setup.block_start
		&& b.tree.scopes[it].end <= setup.block_end))
	// A variable of both scripts has the definitions of the <script> first, wherever it is in the file.
	for v in b.tree.scopes[upper].variables {
		defs := b.tree.variables[v].defs
		if defs.len < 2 || defs.len != b.tree.variables[v].identifiers.len {
			continue
		}
		mut sorted := []ScopeDefinition{cap: defs.len}
		for order in 0 .. 4 {
			sorted << defs.filter(b.vue_setup_order(it, setup) == order)
		}
		b.tree.variables[v].defs = sorted
		b.tree.variables[v].identifiers = sorted.map(it.name)
	}
}

// vue_setup_order is where a definition goes in the code vue-eslint-parser gives to the parser: that of
// the <script>, the imports of the <script setup>, and its block, whose `var`s are defined before the
// variables of the block are moved.
fn (b &ScopeBuilder) vue_setup_order(def ScopeDefinition, setup VueScopeSetup) int {
	start := node_start(def.name)
	if start < setup.block_start || start >= setup.block_end {
		return 0
	}
	if !b.in_vue_block(def.name) {
		return 1
	}
	return if def.parent_kind == 'var' { 2 } else { 3 }
}

// vue_setup_block is the code of a <script setup> that vue-eslint-parser parses as a block after the
// other <script>: all but its imports, its `export … from` and its `export default`, which go out of
// the block. Empty without another <script>.
fn vue_setup_block(root C.vt_node, setup VueScopeSetup) []VueSetupSpan {
	if setup.block_start < 0 {
		return []VueSetupSpan{}
	}
	mut block := []VueSetupSpan{}
	mut from := setup.block_start
	for statement in named_children(root) {
		if node_start(statement) < setup.block_start || node_end(statement) > setup.block_end {
			continue
		}
		out := match node_kind(statement) {
			'import_statement' {
				true
			}
			'export_statement' {
				node_field(statement, 'source') != none || has_child_kind(statement, 'default')
			}
			else {
				false
			}
		}
		if out {
			block << VueSetupSpan{from, node_start(statement)}
			from = node_end(statement)
		}
	}
	block << VueSetupSpan{from, setup.block_end}
	return block
}

// vue_hidden_in_setup: the code out of that block does not see what the block declares (its `var`s are
// of the module). The variable `v` of the program's scope `s` has the definitions of both, as
// remapScope leaves it: whether the reference has none of them it can resolve to.
fn (b &ScopeBuilder) vue_hidden_in_setup(s int, ref ScopeReference, v int) bool {
	variable := b.tree.variables[v]
	if variable.defs.len == 0 || node_kind(b.tree.scopes[s].block) != 'program'
		|| b.in_vue_block(ref.identifier) {
		return false
	}
	seen := ScopeVariable{
		...variable
		defs: variable.defs.filter(it.parent_kind == 'var' || !b.in_vue_block(it.name))
	}
	return seen.defs.len == 0 || !((ref.type_ref && seen.is_type_variable())
		|| (ref.value_ref && seen.is_value_variable()))
}

fn (b &ScopeBuilder) in_vue_block(n C.vt_node) bool {
	start := node_start(n)
	return b.vue_block.any(it.start <= start && start < it.end)
}

// vue_script_setup_scope ports analyzeUsedInTemplateVariables and analyzeScriptSetupVariables.
fn (mut b ScopeBuilder) vue_script_setup_scope(setup VueScopeSetup) {
	// The variables of the global scope and of the module scope (which wins for a name).
	mut variables := map[string]int{}
	for v in b.tree.scopes[0].variables {
		variables[b.tree.variables[v].name] = v
	}
	for child in b.tree.scopes[0].children {
		if b.tree.scopes[child].kind == .esmodule {
			for v in b.tree.scopes[child].variables {
				variables[b.tree.variables[v].name] = v
			}
			break
		}
	}
	mut marked := map[string]bool{}
	for use in setup.uses {
		match use.kind {
			.exact {
				b.vue_mark_used(variables, mut marked, use.name, use)
			}
			.component, .element {
				if !b.vue_mark_component(variables, mut marked, use.name) && use.kind == .element {
					dot := use.name.index('.') or { -1 }
					if dot > 0 {
						b.vue_mark_component(variables, mut marked, use.name[..dot])
					}
				}
			}
		}
	}
	mut through := []int{cap: b.tree.through.len}
	for r in b.tree.through {
		ref := b.tree.references[r]
		from_kind := b.tree.scopes[ref.from].kind
		if ((ref.name in vue_compiler_macros || ref.name in setup.custom_macros)
			&& from_kind in [.global, .esmodule])
			|| ref.name in setup.generic {
			v := b.define_variable(0, ref.name)
			b.tree.references[r].resolved = v
			b.tree.variables[v].references << r
			continue
		}
		through << r
	}
	if through.len != b.tree.through.len {
		removed := b.tree.through.filter(it !in through)
		b.tree.through = through
		b.tree.scopes[0].through = b.tree.scopes[0].through.filter(it !in removed)
	}
}

// vue_mark_component is markSetupReferenceVariableAsUsed: the name, its camelCase or its
// PascalCase, the first that is a default import of a `.vue` file, else the first that is a
// variable of the script.
fn (mut b ScopeBuilder) vue_mark_component(variables map[string]int, mut marked map[string]bool, name string) bool {
	camel := vue.camelized(name)
	first := camel.runes()
	pascal := if first.len > 0 {
		first[0].str().to_upper() + camel[first[0].length_in_bytes()..]
	} else {
		camel
	}
	candidates := [name, camel, pascal]
	for candidate in candidates {
		if v := variables[candidate] {
			if b.vue_is_vue_file_import(b.tree.variables[v]) {
				b.vue_mark_used(variables, mut marked, candidate, vue.TemplateUse{})
				return true
			}
		}
	}
	for candidate in candidates {
		if candidate in variables {
			b.vue_mark_used(variables, mut marked, candidate, vue.TemplateUse{})
			return true
		}
	}
	return false
}

// vue_is_vue_file_import is isVueFileImport: the first definition of the variable is the default
// import (not `import type`) of a `.vue` file.
fn (b &ScopeBuilder) vue_is_vue_file_import(variable ScopeVariable) bool {
	if variable.defs.len == 0 || variable.defs[0].kind != .import_binding {
		return false
	}
	// `import name from …`: the identifier is a child of the import clause itself.
	id := variable.defs[0].node
	clause := node_parent(id) or { return false }
	if node_kind(id) != 'identifier' || node_kind(clause) != 'import_clause' {
		return false
	}
	statement := node_parent(clause) or { return false }
	if has_child_kind(statement, 'type') {
		return false
	}
	source := node_field(statement, 'source') or { return false }
	raw := b.text(source)
	return raw.len > 2 && (cooked_string(raw[1..raw.len - 1], false) or { '' }).ends_with('.vue')
}

// vue_mark_used is markVariableAsUsed: once per name, a variable with a definition gets a
// read-only reference from its own scope at its first name, and counts as used.
fn (mut b ScopeBuilder) vue_mark_used(variables map[string]int, mut marked map[string]bool, name string, use vue.TemplateUse) {
	v := variables[name] or { return }
	if b.tree.variables[v].identifiers.len == 0 || name in marked {
		return
	}
	marked[name] = true
	r := b.tree.references.len
	b.tree.references << ScopeReference{
		identifier:   b.tree.variables[v].identifiers[0]
		name:         name
		from:         b.tree.variables[v].scope
		read:         true
		type_ref:     use.has_kind && use.is_type_reference
		value_ref:    use.has_kind && use.is_value_reference
		resolved:     v
		vue_template: true
	}
	b.tree.variables[v].references << r
	b.tree.variables[v].eslint_used = true
}
