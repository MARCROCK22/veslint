module rules

import estree
import importx
import json2
import jsregexp
import os
import time

// Port of the `import-x/no-useless-path-segments` rule of eslint-plugin-import-x 4.20.1, with its options
// and its fix.

const ix_no_useless_path_segments_messages = {
	'useless': 'Useless path segments for "{{importPath}}", should be "{{proposedPath}}"'
	'error':   ix_resolve_error
}

struct IxNoUselessPathSegments {
	commonjs         bool
	no_useless_index bool
}

fn ix_no_useless_path_segments_options(options []json2.Any) !IxNoUselessPathSegments {
	o := option_object(import_x_no_useless_path_segments, options, ['commonjs', 'noUselessIndex'])!
	return IxNoUselessPathSegments{
		commonjs:         o.bool_value('commonjs')!
		no_useless_index: o.bool_value('noUselessIndex')!
	}
}

// ix_relative_path ports toRelativePath: without a `/` at the end, and with `./` before a name.
fn ix_relative_path(path string) string {
	stripped := if path.ends_with('/') { path[..path.len - 1] } else { path }
	first := stripped.all_before('/')
	return if first in ['.', '..'] { stripped } else { './' + stripped }
}

fn ix_count_parents(names []string) int {
	return names.filter(it == '..').len
}

// IxUselessSegments is the rule at work on a file.
struct IxUselessSegments {
	index_path  jsregexp.JsRegex // a useless `/index` with an extension of the settings, or none
	other_index jsregexp.JsRegex // a `/index` with another extension
	extensions  []string
	no_index    bool
	dir         string
mut:
	modules IxModules
}

// is_below_alias ports isBelowAliasRoot: the directory is not the root of an alias, as a file next to it
// is found with the same prefix.
fn (mut u IxUselessSegments) is_below_alias(import_dir string, path string) bool {
	target := importx.dirname(path)
	if importx.basename(target) != importx.posix_basename(import_dir) {
		return false
	}
	outer := importx.dirname(target)
	prefix := importx.posix_dirname(import_dir)
	mut names := os.ls(outer) or { return false }
	names.sort()
	for name in names {
		file := importx.join(outer, name)
		if os.is_file(file) && !os.is_link(file) && u.modules.path('${prefix}/${name}') == file {
			return true
		}
	}
	return false
}

// proposed is the path to write instead of the one of an import, '' when it is fine.
fn (mut u IxUselessSegments) proposed(request string) ?string {
	units := utf16_units(request)
	has_index := u.no_index && u.index_path.test(units) or { false }
	has_other := u.no_index && u.other_index.test(units) or { false }
	if !request.starts_with('.') {
		if (has_index || has_other) && !request.starts_with('#')
			&& u.modules.kind(request) == .internal {
			path := u.modules.path(request)
			parent := importx.posix_dirname(request)
			if path != '' && parent.contains('/')
				&& !path.contains('${os.path_separator}node_modules${os.path_separator}')
				&& u.is_below_alias(parent, path) {
				for proposed in [parent, parent + '/'] {
					if u.modules.path(proposed) == path {
						return proposed
					}
				}
			}
		}
		return none
	}
	path := u.modules.resolve(request)
	normalized := ix_relative_path(importx.posix_normalize(request))
	other := u.modules.resolve(normalized)
	if normalized != request && (path or { '\0' }) == (other or { '\0' }) {
		return normalized
	}
	if has_index {
		parent := importx.dirname(request)
		if parent !in ['.', '..'] {
			for extension in u.extensions {
				if u.modules.path(parent + extension) != '' {
					return parent + '/'
				}
			}
		}
		return parent
	}
	found := path or { '' }
	if has_other && found != '' {
		parent := importx.posix_dirname(request)
		for proposed in [parent, parent + '/'] {
			if u.modules.path(proposed) == found {
				return proposed
			}
		}
	}
	if request.starts_with('./') || path == none {
		return none
	}
	// A module of node (an alias) is relative to nothing: ESLint throws there.
	if found == '' {
		return none
	}
	names := request.split('/')
	parents := ix_count_parents(names)
	expected := ix_count_parents(importx.relative(u.dir, found).split(os.path_separator))
	diff := parents - expected
	if diff <= 0 {
		return none
	}
	mut kept := names[..expected].clone()
	if parents + diff < names.len {
		kept << names[parents + diff..]
	}
	return ix_relative_path(kept.join('/'))
}

fn (mut c Checker) lint_import_x_no_useless_path_segments(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	o := ix_no_useless_path_segments_options(c.rule_options(import_x_no_useless_path_segments))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	modules := c.ix_modules_of(abs_path) or { return findings }
	extensions := modules.resolver.extensions()
	mut rule := IxUselessSegments{
		index_path:  c.cached_js_regex('^[^?#]*\\/index(\\' + extensions.join('|\\') + ')?$', '')!
		other_index: c.cached_js_regex(r'^[^?#]*\/index\.[^/?#]+$', '')!
		extensions:  extensions
		no_index:    o.no_useless_index
		dir:         importx.dirname(abs_path)
		modules:     modules
	}
	for source in c.ix_sources(t, IxVisitorOptions{ commonjs: o.commonjs }) {
		stats.checked++
		proposed := rule.proposed(source.value) or { continue }
		finding := c.ix_source_finding(t, source.source, 'useless', {
			'importPath':   source.value
			'proposedPath': proposed
		})
		findings << if proposed == '' {
			finding
		} else {
			c.ix_with_text(t, finding, source.source, js_json_stringify(json2.Any(proposed)))!
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return rule.modules.finish(findings)
}
