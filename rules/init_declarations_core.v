module rules

import json2
import time

// Port of the `init-declarations` rule of ESLint 10.17.0, with its options; typescript-eslint's rule of
// the same name, whose helpers this one uses, is in init_declarations.v.

const ceid_messages = {
	'initialized':    "Variable '{{idName}}' should be initialized on declaration."
	'notInitialized': "Variable '{{idName}}' should not be initialized on declaration."
}

struct CeidOptions {
	mode                 string // 'always' or 'never'
	ignore_for_loop_init bool
}

fn ceid_options(options []json2.Any) !CeidOptions {
	mode := if options.len > 0 { options[0] } else { json2.Any('always') }
	if mode !is string || mode.str() !in ['always', 'never'] {
		return error('the first option of `${core_init_declarations}` must be "always" or "never"')
	}
	o := option_object(core_init_declarations, if options.len > 1 {
		options[1..]
	} else {
		[]json2.Any{}
	}, ['ignoreForLoopInit'])!
	return CeidOptions{
		mode:                 mode.str()
		ignore_for_loop_init: o.bool_value('ignoreForLoopInit')!
	}
}

fn (mut c Checker) lint_core_init_declarations(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	o := ceid_options(c.rule_options(core_init_declarations))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	// Set on entering a declared TSModuleDeclaration, cleared on leaving one.
	mut inside_declared_namespace := false
	for step in t.steps() {
		node := step.node
		typ := t.typ(node)
		if typ == .ts_module_declaration && ceu_flag(t, node, .declare_) {
			inside_declared_namespace = !step.leave
			continue
		}
		if !step.leave || typ != .variable_declaration {
			continue
		}
		stats.checked++
		if ceu_flag(t, node, .declare_) || inside_declared_namespace {
			continue
		}
		kind := ceu_text(t, node, .kind)
		parent := ceu_parent(t, node)
		is_ignored_for_loop := o.ignore_for_loop_init && parent >= 0 && tsid_is_for_loop(t, parent)
		for declaration in t.list(node, .declarations) or { []int{} } {
			id := ceu_child(t, declaration, .id)
			initialized := tsid_is_initialized(t, declaration)
			mut message_id := ''
			if o.mode == 'always' && !initialized {
				message_id = 'initialized'
			} else if o.mode == 'never' && kind !in ['const', 'using', 'await using'] && initialized
				&& !is_ignored_for_loop {
				message_id = 'notInitialized'
			}
			if message_id != '' && ceu_is_type(t, id, .identifier) {
				findings << Finding{
					stmt:       c.es_tree_position(t, declaration)
					message_id: message_id
					data:       {
						'idName': ceu_name(t, id)
					}
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
