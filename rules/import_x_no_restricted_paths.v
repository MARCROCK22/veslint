module rules

import globs
import importx
import json2
import os
import time

// Port of the `import-x/no-restricted-paths` rule of eslint-plugin-import-x 4.20.1, with its options.

const ix_no_restricted_paths_messages = {
	'path':      'Restricted path exceptions must be descendants of the configured `from` path for that zone.'
	'mixedGlob': 'Restricted path `from` must contain either only glob patterns or none'
	'glob':      'Restricted path exceptions must be glob patterns when `from` contains glob patterns'
	'zone':      'Unexpected path "{{importPath}}" imported in restricted zone.{{extra}}'
	'error':     ix_resolve_error
}

// IxZone is a zone of the option.
struct IxZone {
	target  []string
	from    []string
	except  []string
	message string
}

struct IxNoRestrictedPaths {
	zones []IxZone
	base  string
}

// ix_texts reads a text, or a list of them.
fn ix_texts(o OptionObject, key string) ![]string {
	value := o.values[key] or { return [] }
	return if value is string { [value] } else { o.string_list(key)! }
}

fn ix_no_restricted_paths_options(options []json2.Any) !IxNoRestrictedPaths {
	o := option_object(import_x_no_restricted_paths, options, ['zones', 'basePath'])!
	mut zones := []IxZone{}
	if list := o.values['zones'] {
		for item in list.as_array() {
			zone := option_object(import_x_no_restricted_paths, [item], ['target', 'from', 'except',
				'message'])!
			zones << IxZone{
				target:  ix_texts(zone, 'target')!
				from:    ix_texts(zone, 'from')!
				except:  ix_texts(zone, 'except')!
				message: (zone.values['message'] or { json2.Any('') }).str()
			}
		}
	}
	return IxNoRestrictedPaths{
		zones: zones
		base:  (o.values['basePath'] or { json2.Any('') }).str()
	}
}

// ix_contains_path ports containsPath: `path` is `target` or in it.
fn ix_contains_path(path string, target string) bool {
	relative := importx.relative(target, path)
	return relative == '' || !relative.starts_with('..')
}

const ix_path_glob = globs.MinimatchOptions{
	windows_paths_no_escape: true
}

// IxException is an exception of a zone with globs: the pattern as it is, and from the base.
struct IxException {
	matchers []globs.Minimatch
	negate   bool
}

// IxValidator is what a `from` of a zone restricts.
struct IxValidator {
	everything bool // globs and paths in one `from`
	invalid    string
	path       string
	glob       ?globs.Minimatch
	exceptions []IxException
	inner      []string
}

fn (v &IxValidator) restricts(path string) bool {
	if v.everything {
		return true
	}
	if glob := v.glob {
		return glob.matches(path)
	}
	return ix_contains_path(path, v.path)
}

fn (v &IxValidator) is_exception(path string) bool {
	return v.exceptions.any(it.matchers.any(it.matches(path)) != it.negate)
		|| v.inner.any(ix_contains_path(path, it))
}

// ix_validators ports makePathValidators.
fn (mut m IxModules) ix_validators(zone IxZone, base string) ![]IxValidator {
	patterns := zone.from.filter(globs.is_glob(it)).len
	if patterns > 0 && patterns < zone.from.len {
		return [IxValidator{
			everything: true
			invalid:    'mixedGlob'
		}]
	}
	mut out := []IxValidator{}
	for from in zone.from {
		path := importx.resolve(base, from)
		if patterns > 0 {
			mut exceptions := []IxException{}
			for except in zone.except {
				pattern := except.trim_left('!')
				mut matchers := []globs.Minimatch{}
				for text in [pattern, importx.resolve(base, pattern)] {
					matchers << globs.new_minimatch(text, globs.MinimatchOptions{
						dot:                     true
						windows_paths_no_escape: true
					})!
				}
				exceptions << IxException{
					matchers: matchers
					negate:   (except.len - pattern.len) % 2 == 1
				}
			}
			out << IxValidator{
				invalid:    if zone.except.all(globs.is_glob(it)) { '' } else { 'glob' }
				glob:       globs.new_minimatch(path, ix_path_glob)!
				exceptions: exceptions
			}
			continue
		}
		inner := zone.except.map(importx.resolve(path, it))
		mut invalid := ''
		for exception in inner {
			if m.kind(importx.relative(path, exception)) == .parent {
				invalid = 'path'
				break
			}
		}
		out << IxValidator{
			invalid: invalid
			path:    path
			inner:   inner
		}
	}
	return out
}

fn (mut c Checker) lint_import_x_no_restricted_paths(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	o := ix_no_restricted_paths_options(c.rule_options(import_x_no_restricted_paths))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	base := importx.resolve(os.getwd(), o.base)
	mut zones := []IxZone{}
	for zone in o.zones {
		for target in zone.target {
			path := importx.resolve(base, target)
			matches := if globs.is_glob(path) {
				globs.minimatch(abs_path, path, ix_path_glob)!
			} else {
				ix_contains_path(abs_path, path)
			}
			if matches {
				zones << zone
				break
			}
		}
	}
	if zones.len == 0 {
		return findings
	}
	mut modules := c.ix_modules_of(abs_path) or { return findings }
	mut validators := [][]IxValidator{}
	for source in c.ix_sources(t, IxVisitorOptions{ commonjs: true }) {
		stats.checked++
		path := modules.path(source.value)
		if path == '' {
			continue
		}
		if validators.len == 0 {
			for zone in zones {
				validators << modules.ix_validators(zone, base)!
			}
		}
		for i, zone in zones {
			applicable := validators[i].filter(it.restricts(path))
			for validator in applicable {
				if validator.invalid != '' {
					findings << c.ix_source_finding(t, source.source, validator.invalid, {})
				}
			}
			for validator in applicable {
				if validator.invalid == '' && !validator.is_exception(path) {
					findings << c.ix_source_finding(t, source.source, 'zone', {
						'importPath': source.value
						'extra':      if zone.message == '' { '' } else { ' ' + zone.message }
					})
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return modules.finish(findings)
}
