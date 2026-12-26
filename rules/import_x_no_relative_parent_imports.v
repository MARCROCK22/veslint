module rules

import importx
import json2
import os
import time

// Port of the `import-x/no-relative-parent-imports` rule of eslint-plugin-import-x 4.20.4, with its
// options.

const ix_no_relative_parent_imports_messages = {
	'noAllowed': "Relative imports from parent directories are not allowed. Please either pass what you're importing through at runtime (dependency injection), move `{{filename}}` to same directory as `{{depPath}}` or consider making `{{depPath}}` a package."
	'error':     ix_resolve_error
}

struct IxNoRelativeParentImports {
	visitor        IxVisitorOptions
	max_levels     int
	ignore_private bool
}

fn ix_no_relative_parent_imports_options(options []json2.Any) !IxNoRelativeParentImports {
	o := option_object(import_x_no_relative_parent_imports, options, ['commonjs', 'amd', 'esmodule',
		'ignore', 'maxLevels', 'ignorePrivateImports'])!
	return IxNoRelativeParentImports{
		visitor:        ix_visitor_options(o, IxVisitorOptions{})!
		max_levels:     (o.values['maxLevels'] or { json2.Any(0) }).int()
		ignore_private: o.bool_value('ignorePrivateImports')!
	}
}

// ix_matches_imports_key ports matchesImportsKey: an exact key of `imports`, or one with a `*`.
fn ix_matches_imports_key(specifier string, key string) bool {
	star := key.index('*') or { return specifier == key }
	base := key[..star]
	trailer := key[star + 1..]
	return specifier.starts_with(base) && specifier != base
		&& (trailer == '' || (specifier.ends_with(trailer) && specifier.len >= key.len))
}

fn (mut c Checker) lint_import_x_no_relative_parent_imports(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	o := ix_no_relative_parent_imports_options(c.rule_options(import_x_no_relative_parent_imports))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	mut modules := c.ix_modules_of(abs_path) or { return findings }
	mut private := ?[]string(none)
	for source in c.ix_sources(t, o.visitor) {
		stats.checked++
		if o.ignore_private && source.value.starts_with('#') {
			keys := private or {
				mut keys := []string{}
				if found := modules.resolver.manifest(abs_path) {
					if imports := found.data['imports'] {
						if imports is map[string]json2.Any {
							keys = imports.keys()
						}
					}
				}
				private = keys
				keys
			}
			if keys.any(ix_matches_imports_key(source.value, it)) {
				continue
			}
		}
		path := modules.path(source.value)
		if modules.kind_at(source.value, path) == .external || path == '' {
			continue
		}
		relative := importx.relative(importx.dirname(modules.resolver.filename_for(abs_path, path)), path)
		if modules.kind(relative) != .parent {
			continue
		}
		parts := relative.split(os.path_separator)
		mut levels := 0
		for levels < parts.len && parts[levels] == '..' {
			levels++
		}
		if levels > o.max_levels {
			findings << c.ix_source_finding(t, source.source, 'noAllowed', {
				'filename': importx.basename(c.unnames_file_path(abs_path))
				'depPath':  source.value
			})
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return modules.finish(findings)
}
