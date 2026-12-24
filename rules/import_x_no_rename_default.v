module rules

import estree
import importx
import json2
import time

// Port of the `import-x/no-rename-default` rule of eslint-plugin-import-x 4.20.4, with its options.

const ix_no_rename_default_messages = {
	'renameDefault': 'Caution: `{{importBasename}}` has a default export `{{defaultExportName}}`. This {{requiresOrImports}} `{{defaultExportName}}` as `{{importName}}`. Check if you meant to write `{{suggestion}}` instead.'
	'error':         ix_resolve_error
}

struct IxNoRenameDefault {
	commonjs       bool
	prevents_bound bool
	whitelist      []string
}

fn ix_no_rename_default_options(options []json2.Any) !IxNoRenameDefault {
	o := option_object(import_x_no_rename_default, options, ['commonjs', 'preventRenamingBindings',
		'whitelist'])!
	return IxNoRenameDefault{
		commonjs:       o.bool_value('commonjs')!
		prevents_bound: 'preventRenamingBindings' !in o.values
			|| o.bool_value('preventRenamingBindings')!
		whitelist:      o.string_list('whitelist')!
	}
}

// ix_identifier_tokens ports toIdentifierTokens: the words of a name, in lower case.
fn ix_identifier_tokens(name string) []string {
	mut out := []string{}
	mut start := 0
	for i in 0 .. name.len + 1 {
		if i < name.len && name[i].is_alnum() {
			if i > start && name[i].is_capital() && (!name[i - 1].is_capital()
				|| (i + 1 < name.len && name[i + 1] >= `a` && name[i + 1] <= `z`)) {
				out << name[start..i].to_lower()
				start = i
			}
			continue
		}
		if i > start {
			out << name[start..i].to_lower()
		}
		start = i + 1
	}
	return out
}

// ix_strip_module_suffix ports stripModuleSuffix.
fn ix_strip_module_suffix(name string) string {
	mut base := name
	for suffix in ['.d.ts', '.d.cts', '.d.mts'] {
		if base.ends_with(suffix) {
			base = base[..base.len - suffix.len]
			break
		}
	}
	dot := base.last_index('.') or { return base }
	return if dot + 1 < base.len { base[..dot] } else { base }
}

// ix_module_name ports getModuleName: the name of a package, or of the file of it, a specifier says.
fn ix_module_name(source string) string {
	specifier := source.all_before('?').all_before('#')
	if specifier == '' || specifier.starts_with('.') || importx.is_absolute(specifier) {
		return ''
	}
	parts := specifier.split('/')
	own := if specifier.starts_with('@') { 2 } else { 1 }
	if parts.len < own || parts[own - 1] == '' {
		return ''
	}
	package_name := parts[own - 1]
	subpath := parts[own..]
	if subpath.len == 0 {
		return package_name
	}
	mut name := ix_strip_module_suffix(subpath.last())
	if name == 'index' && subpath.len > 1 {
		name = ix_strip_module_suffix(subpath[subpath.len - 2])
	}
	return if name in ['', 'index'] { package_name } else { name }
}

// ix_is_module_name ports isModuleName.
fn ix_is_module_name(source string, local string) bool {
	name := ix_module_name(source)
	if name == '' {
		return false
	}
	tokens := ix_identifier_tokens(name)
	return tokens == ix_identifier_tokens(local)
		|| (tokens.len == 1 && vue_js_to_lower(name) == vue_js_to_lower(local))
}

fn (mut c Checker) lint_import_x_no_rename_default(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	o := ix_no_rename_default_options(c.rule_options(import_x_no_rename_default))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	mut modules := c.ix_modules_of(abs_path) or { return findings }
	mut types := [estree.NodeType.import_default_specifier, .import_specifier]
	if o.commonjs {
		types << .variable_declarator
	}
	for node in ix_nodes(t, types) {
		stats.checked++
		mut source := -1
		mut name := ''
		mut requires := false
		mut destructures := false
		if t.typ(node) == .variable_declarator {
			id := prm_child(t, node, .id)
			call := prm_child(t, node, .init)
			if id < 0 || t.typ(id) !in [.identifier, .object_pattern]
				|| !ix_is_static_require(t, call) {
				continue
			}
			requires = true
			source = (t.list(call, .arguments) or { continue })[0]
			if t.typ(id) == .identifier {
				name = prm_name(t, id)
			} else {
				destructures = true
				found := (t.list(id, .properties) or { []int{} }).filter(prm_name(t, prm_child(t,
					it, .key)) == 'default')
				if found.len == 0 {
					continue
				}
				value := prm_child(t, found[0], .value)
				if value >= 0 && t.typ(value) == .identifier {
					name = prm_name(t, value)
				}
			}
		} else {
			source = prm_child(t, t.nodes[node].parent, .source)
			name = prm_name(t, prm_child(t, node, .local))
		}
		target := ix_value(t, source)
		if target in o.whitelist || (target == '' && !requires) {
			continue
		}
		info := modules.info(target) or { continue }
		if problem := info.facts.error {
			findings << c.ix_source_error(t, problem, source)
			continue
		}
		declared := info.facts.default_name or { continue }
		if declared.bound && !o.prevents_bound {
			continue
		}
		is_specifier := t.typ(node) == .import_specifier
		if is_specifier && ix_value(t, prm_child(t, node, .imported)) != 'default' {
			continue
		}
		if name == declared.name || ix_is_module_name(target, name) {
			continue
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'renameDefault'
			data:       {
				'importBasename':    importx.basename(info.path)
				'defaultExportName': declared.name
				'importName':        name
				'requiresOrImports': if requires { 'requires' } else { 'imports' }
				'suggestion':        if destructures {
					"const { default: ${declared.name} } = require('${target}')"
				} else if requires {
					"const ${declared.name} = require('${target}')"
				} else if is_specifier {
					"import { default as ${declared.name} } from '${target}'"
				} else {
					"import ${declared.name} from '${target}'"
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return modules.finish(findings)
}
