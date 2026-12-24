module rules

import importx
import json2
import os
import time

// Port of the `import-x/no-relative-packages` rule of eslint-plugin-import-x 4.20.4, with its options and
// its fix.

const ix_no_relative_packages_messages = {
	'noAllowed':      'Relative import from another package is not allowed. Use `{{properImport}}` instead of `{{importPath}}`'
	'noAllowedNoFix': 'Relative import from another package is not allowed. No safe package import could be determined for "{{importPath}}".'
	'error':          ix_resolve_error
}

fn ix_no_relative_packages_options(options []json2.Any) !IxVisitorOptions {
	o := option_object(import_x_no_relative_packages, options, ['commonjs', 'amd', 'esmodule',
		'ignore'])!
	return ix_visitor_options(o, IxVisitorOptions{})!
}

// ix_package_suffix is what follows the name of the package in the import of one of its files.
fn ix_package_suffix(request string, suffix string) string {
	base := importx.basename(suffix)
	dir := if suffix.len > base.len { suffix[..suffix.len - base.len - 1] } else { '' }
	mut name := base[..base.len - importx.extname(base).len]
	if base.ends_with('.d.ts') || base.ends_with('.d.cts') || base.ends_with('.d.mts') {
		name = name#[..-2]
	}
	extension := importx.extname(request)
	if extension != '' {
		return if dir == '' { name + extension } else { dir + os.path_separator + name + extension }
	}
	// The import of a directory is the one of its index; `./index` is already a file.
	if name == 'index' && importx.basename(request) != 'index' {
		return dir
	}
	return importx.join(dir, name)
}

// resolves_to tells whether a module of the file is at `path`, without telling of an error.
fn (mut m IxModules) resolves_to(name string, path string) bool {
	found := m.resolver.resolve(name.replace('\\', '/'), m.file, m.file) or { return false }
	return found.found && found.path == path
}

fn (mut c Checker) lint_import_x_no_relative_packages(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	o := ix_no_relative_packages_options(c.rule_options(import_x_no_relative_packages))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	mut modules := c.ix_modules_of(abs_path) or { return findings }
	for source in c.ix_sources(t, o) {
		stats.checked++
		path := modules.path(source.value)
		if modules.kind_at(source.value, path) !in [.parent, .index, .sibling] || path == '' {
			continue
		}
		target := modules.resolver.named_package(path) or { continue }
		own := modules.resolver.named_package(abs_path) or { continue }
		if target.name() == own.name() {
			continue
		}
		suffix := ix_package_suffix(source.value, importx.relative(target.dir, path))
		inner := importx.join(target.name(), suffix)
		mut proper := ''
		if modules.resolves_to(target.name(), path) {
			proper = target.name()
		} else if modules.resolves_to(inner, path) {
			proper = inner.replace('\\', '/')
		}
		if proper == '' {
			findings << c.ix_source_finding(t, source.source, 'noAllowedNoFix', {
				'importPath': source.value
			})
			continue
		}
		finding := c.ix_source_finding(t, source.source, 'noAllowed', {
			'importPath':   source.value
			'properImport': proper
		})
		findings << c.ix_with_text(t, finding, source.source, js_json_stringify(json2.Any(proper)))!
	}
	stats.eval_ms += ms(sw.elapsed())
	return modules.finish(findings)
}
