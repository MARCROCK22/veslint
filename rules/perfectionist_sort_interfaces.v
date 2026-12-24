module rules

import time

// Port of the `perfectionist/sort-interfaces` rule of eslint-plugin-perfectionist 5.14.0: the
// members of an interface sorted as sort-object-types sorts the ones of an object type
// (perfectionist_sort_object_types_common.v), with the same options and defaults.

const pfit_messages = {
	'unexpectedInterfacePropertiesOrder':      'Expected "{{right}}" to come before "{{left}}".'
	'unexpectedInterfacePropertiesGroupOrder': 'Expected "{{right}}" ({{rightGroup}}) to come before "{{left}}" ({{leftGroup}}).'
	'extraSpacingBetweenInterfaceMembers':     'Extra spacing between "{{left}}" and "{{right}}".'
	'missedSpacingBetweenInterfaceMembers':    'Missed spacing between "{{left}}" and "{{right}}".'
}

const pfit_message_ids = PfMessageIds{
	missed_spacing:         'missedSpacingBetweenInterfaceMembers'
	extra_spacing:          'extraSpacingBetweenInterfaceMembers'
	unexpected_group_order: 'unexpectedInterfacePropertiesGroupOrder'
	unexpected_order:       'unexpectedInterfacePropertiesOrder'
}

fn (mut c Checker) lint_perfectionist_sort_interfaces(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	t := c.es_tree(root, abs_path) or { return []Finding{} }
	mut ctx := c.pf_context(t, perfectionist_sort_interfaces)
	ctx.pf_sorters([.ts_interface_declaration], fn (mut ctx PfContext, node int, matched []string) ! {
		body := ctx.t.node(node, .body) or { return }
		elements := ctx.t.list(body, .body) or { return }
		ctx.pfot_sort(elements, [node], matched, pfit_message_ids)!
	})!
	stats.checked++
	stats.eval_ms += ms(sw.elapsed())
	return ctx.findings
}
