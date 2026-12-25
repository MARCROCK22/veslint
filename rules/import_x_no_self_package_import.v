module rules

import globs
import importx
import json2
import os
import time

// Port of the `import-x/no-self-package-import` rule of eslint-plugin-import-x 4.20.4, with its options.

const ix_no_self_package_import_messages = {
	'selfPackageImport': "'{{importPath}}' imports '{{packageName}}' through its own exports. Use a relative import instead."
	'error':             ix_resolve_error
}

struct IxNoSelfPackageImport {
	allow_in_files []string
	ignore_types   bool
}

fn ix_no_self_package_import_options(options []json2.Any) !IxNoSelfPackageImport {
	o := option_object(import_x_no_self_package_import, options, ['allowInFiles', 'ignoreTypeImports'])!
	return IxNoSelfPackageImport{
		allow_in_files: o.string_list('allowInFiles')!
		ignore_types:   o.bool_value('ignoreTypeImports')!
	}
}

// ix_is_file_allowed ports isFileAllowed.
fn ix_is_file_allowed(patterns []string, file string) bool {
	for pattern in patterns {
		if globs.minimatch(file, pattern, globs.MinimatchOptions{ dot: true }) or { false } {
			return true
		}
		if globs.minimatch(file, importx.resolve(os.getwd(), pattern), globs.MinimatchOptions{
			dot:                     true
			windows_paths_no_escape: true
		}) or { false } {
			return true
		}
	}
	return false
}

// ix_has_invalid_segment ports hasInvalidSegment: a `.`, a `..` or a `node_modules`, also written with `%`.
fn ix_has_invalid_segment(text string) bool {
	for segment in text.replace('\\', '/').split('/') {
		mut decoded := []u8{}
		mut i := 0
		mut valid := true
		for i < segment.len {
			if segment[i] == `%` {
				if i + 2 >= segment.len || !segment[i + 1].is_hex_digit()
					|| !segment[i + 2].is_hex_digit() {
					valid = false
					break
				}
				decoded << u8('0x${segment[i + 1..i + 3]}'.int())
				i += 3
				continue
			}
			decoded << segment[i]
			i++
		}
		name := if valid { decoded.bytestr() } else { segment }
		if name.to_lower_ascii() in ['.', '..', 'node_modules'] {
			return true
		}
	}
	return false
}

// ix_has_export_target ports hasExportTarget: some condition gives a file of the package.
fn ix_has_export_target(target json2.Any) bool {
	return match target {
		string {
			target.starts_with('./') && !target.ends_with('/')
				&& !ix_has_invalid_segment(target[2..])
		}
		[]json2.Any {
			target.any(ix_has_export_target(it))
		}
		map[string]json2.Any {
			target.values().any(ix_has_export_target(it))
		}
		else {
			false
		}
	}
}

// ix_is_exported ports isExported: the `exports` of a package have the subpath.
fn ix_is_exported(exports json2.Any, subpath string) bool {
	mut targets := map[string]json2.Any{}
	targets['.'] = exports
	if exports is map[string]json2.Any {
		subpaths := exports.keys().filter(it.starts_with('.')).len
		if subpaths > 0 && subpaths < exports.len {
			return false
		}
		if subpaths > 0 {
			targets = exports.clone()
		}
	}
	if !subpath.contains('*') && !subpath.ends_with('/') {
		if target := targets[subpath] {
			return ix_has_export_target(target)
		}
	}
	mut best := ''
	mut best_star := -1
	for key in targets.keys() {
		star := key.index('*') or { continue }
		if star != key.last_index('*') or { -1 } {
			continue
		}
		trailer := key[star + 1..]
		if !subpath.starts_with(key[..star]) || subpath == key[..star]
			|| (trailer != '' && (!subpath.ends_with(trailer) || subpath.len < key.len)) {
			continue
		}
		if star > best_star || (star == best_star && key.len > best.len) {
			best = key
			best_star = star
		}
	}
	if best_star < 0 {
		return false
	}
	matched := subpath#[best_star..subpath.len - (best.len - best_star - 1)]
	return !ix_has_invalid_segment(matched)
		&& ix_has_export_target(targets[best] or { json2.Any('') })
}

fn (mut c Checker) lint_import_x_no_self_package_import(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	o := ix_no_self_package_import_options(c.rule_options(import_x_no_self_package_import))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	if ix_is_file_allowed(o.allow_in_files, abs_path) {
		return findings
	}
	mut modules := c.ix_modules_of(abs_path) or { return findings }
	own := modules.resolver.manifest(abs_path) or { return findings }
	exports := own.data['exports'] or { return findings }
	name := own.name()
	if name == '' || exports is json2.Null {
		return findings
	}
	for source in c.ix_sources(t, IxVisitorOptions{ commonjs: true }) {
		stats.checked++
		if source.value != name && !source.value.starts_with(name + '/') {
			continue
		}
		if !ix_is_exported(exports, '.' + source.value[name.len..])
			|| (o.ignore_types && ix_is_type_only(t, source.importer)) {
			continue
		}
		// An alias, or a module of node, may have the name of the package.
		if path := modules.resolve(source.value) {
			real := if path == '' { '' } else { modules.resolver.package_name(path) }
			if path == '' || (real != '' && real != name) {
				continue
			}
		}
		findings << c.ix_source_finding(t, source.source, 'selfPackageImport', {
			'importPath':  source.value
			'packageName': name
		})
	}
	stats.eval_ms += ms(sw.elapsed())
	return modules.finish(findings)
}
