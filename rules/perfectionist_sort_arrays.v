module rules

import time

// Port of the `perfectionist/sort-arrays` rule of eslint-plugin-perfectionist 5.14.0: the elements
// of any array (or of `new Array(…)`) that a `useConfigurationIf` of its options matches, sorted as
// sort-array-includes sorts them (perfectionist_sort_arrays_common.v), with the same options and
// defaults.

const pfar_messages = {
	'missedSpacingBetweenArraysMembers': 'Missed spacing between "{{left}}" and "{{right}}".'
	'extraSpacingBetweenArraysMembers':  'Extra spacing between "{{left}}" and "{{right}}".'
	'unexpectedArraysGroupOrder':        'Expected "{{right}}" ({{rightGroup}}) to come before "{{left}}" ({{leftGroup}}).'
	'unexpectedArraysOrder':             'Expected "{{right}}" to come before "{{left}}".'
}

const pfar_message_ids = PfMessageIds{
	missed_spacing:         'missedSpacingBetweenArraysMembers'
	extra_spacing:          'extraSpacingBetweenArraysMembers'
	unexpected_group_order: 'unexpectedArraysGroupOrder'
	unexpected_order:       'unexpectedArraysOrder'
}

fn (mut c Checker) lint_perfectionist_sort_arrays(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	t := c.es_tree(root, abs_path) or { return []Finding{} }
	mut ctx := c.pf_context(t, perfectionist_sort_arrays)
	ctx.pf_sorters([.new_expression, .array_expression], fn (mut ctx PfContext, node int, matched []string) ! {
		ctx.pfsa_sort_array(node, matched, pf_decode_defaults(pfai_default_options), pfar_message_ids,
			true)!
	})!
	stats.checked++
	stats.eval_ms += ms(sw.elapsed())
	return ctx.findings
}
