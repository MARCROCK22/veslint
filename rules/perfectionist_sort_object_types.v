module rules

import time

// Port of the `perfectionist/sort-object-types` rule of eslint-plugin-perfectionist 5.14.0: the
// members of an object type sorted (perfectionist_sort_object_types_common.v), with all its
// options, the `perfectionist` settings and the fixes.

const pfot_messages = {
	'unexpectedObjectTypesOrder':            'Expected "{{right}}" to come before "{{left}}".'
	'unexpectedObjectTypesGroupOrder':       'Expected "{{right}}" ({{rightGroup}}) to come before "{{left}}" ({{leftGroup}}).'
	'extraSpacingBetweenObjectTypeMembers':  'Extra spacing between "{{left}}" and "{{right}}".'
	'missedSpacingBetweenObjectTypeMembers': 'Missed spacing between "{{left}}" and "{{right}}".'
}

const pfot_message_ids = PfMessageIds{
	missed_spacing:         'missedSpacingBetweenObjectTypeMembers'
	extra_spacing:          'extraSpacingBetweenObjectTypeMembers'
	unexpected_group_order: 'unexpectedObjectTypesGroupOrder'
	unexpected_order:       'unexpectedObjectTypesOrder'
}

fn (mut c Checker) lint_perfectionist_sort_object_types(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	t := c.es_tree(root, abs_path) or { return []Finding{} }
	mut ctx := c.pf_context(t, perfectionist_sort_object_types)
	ctx.pf_sorters([.ts_type_literal], fn (mut ctx PfContext, node int, matched []string) ! {
		elements := ctx.t.list(node, .members) or { return }
		parent_nodes := pf_parent_nodes_with_types(ctx.t, node, -1, pfot_parent_types, false)
		ctx.pfot_sort(elements, parent_nodes, matched, pfot_message_ids)!
	})!
	stats.checked++
	stats.eval_ms += ms(sw.elapsed())
	return ctx.findings
}
