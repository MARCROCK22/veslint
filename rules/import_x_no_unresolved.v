module rules

import importx
import json2
import os
import time

// Port of the `import-x/no-unresolved` rule of eslint-plugin-import-x 4.20.1, with its options.

const ix_no_unresolved_messages = {
	'unresolved':     "Unable to resolve path to module '{{module}}'."
	'casingMismatch': 'Casing of {{module}} does not match the underlying filesystem.'
	'error':          ix_resolve_error
}

struct IxNoUnresolved {
	visitor               IxVisitorOptions
	case_sensitive        bool
	case_sensitive_strict bool
	include_types         bool
}

fn ix_no_unresolved_options(options []json2.Any) !IxNoUnresolved {
	o := option_object(import_x_no_unresolved, options, ['commonjs', 'amd', 'esmodule', 'ignore',
		'caseSensitive', 'caseSensitiveStrict', 'includeTypes'])!
	return IxNoUnresolved{
		visitor:               ix_visitor_options(o, IxVisitorOptions{})!
		case_sensitive:        'caseSensitive' !in o.values || o.bool_value('caseSensitive')!
		case_sensitive_strict: o.bool_value('caseSensitiveStrict')!
		include_types:         o.bool_value('includeTypes')!
	}
}

fn (mut c Checker) lint_import_x_no_unresolved(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	o := ix_no_unresolved_options(c.rule_options(import_x_no_unresolved))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	mut modules := c.ix_modules_of(abs_path) or { return findings }
	checks_case := (o.case_sensitive || o.case_sensitive_strict)
		&& !importx.case_sensitive(os.getwd())
	for source in c.ix_sources(t, o.visitor) {
		stats.checked++
		if !o.include_types && (t.string_of(source.importer, .import_kind) or { '' } == 'type'
			|| t.string_of(source.importer, .export_kind) or { '' } == 'type') {
			continue
		}
		path := modules.resolve(source.value) or {
			findings << c.ix_source_finding(t, source.source, 'unresolved', {
				'module': source.value
			})
			continue
		}
		if checks_case && path != ''
			&& !importx.exists_with_case(path, os.getwd(), o.case_sensitive_strict) {
			findings << c.ix_source_finding(t, source.source, 'casingMismatch', {
				'module': source.value
			})
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return modules.finish(findings)
}
