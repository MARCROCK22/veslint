module rules

import json2

// The steps that the rules of eslint-plugin-perfectionist 5.14.0 with dependencies between their
// nodes repeat: a sorting node added to the last partition or to a new one, and the partitions
// sorted by their groups, then by their dependencies, and reported.

// pf_add_sorting_node adds the node to the last partition, or to a new one when the partition
// options start one at it (shouldPartition).
fn (ctx &PfContext) pf_add_sorting_node(mut partitions [][]PfSortingNode, options map[string]json2.Any, sorting_node PfSortingNode) ! {
	mut last_node := ?int(none)
	last_partition := partitions.last()
	if last_partition.len > 0 {
		last_node = last_partition.last().node
	}
	if ctx.pf_should_partition(options, last_node, sorting_node.node, '')! {
		partitions << []PfSortingNode{}
	}
	partitions[partitions.len - 1] << PfSortingNode{
		...sorting_node
		partition_id: partitions.len
	}
}

// pf_report_with_dependencies sorts the nodes of each partition by their groups, and all of them by
// their dependencies (sortNodesExcludingEslintDisabled of those rules), and reports them.
// `is_node_ignored` is the isNodeIgnored of sortNodesByGroups (nil when not given).
fn (mut ctx PfContext) pf_report_with_dependencies(partitions [][]PfSortingNode, dependencies PfDependencies, computer PfComparatorComputer, options map[string]json2.Any, ids PfMessageIds, is_node_ignored PfNodeIgnored) ! {
	mut nodes := []PfSortingNode{}
	mut sorted := []PfSortingNode{}
	mut sorted_excluding_disabled := []PfSortingNode{}
	for partition in partitions {
		nodes << partition
		sorted << pf_sort_nodes_by_groups_with(partition, computer, options, false, is_node_ignored,
			unsafe { nil })!
		sorted_excluding_disabled << pf_sort_nodes_by_groups_with(partition, computer, options,
			true, is_node_ignored, unsafe { nil })!
	}
	sorted = dependencies.pf_sort_nodes_by_dependencies(sorted, false)
	sorted_excluding_disabled = dependencies.pf_sort_nodes_by_dependencies(sorted_excluding_disabled,
		true)
	ctx.pf_report_all_errors_full(nodes, sorted, sorted_excluding_disabled, options, ids, PfReportExtras{
		dependencies: dependencies
	})!
}

// pf_flat are the nodes of the partitions, in order.
fn pf_flat(partitions [][]PfSortingNode) []PfSortingNode {
	mut out := []PfSortingNode{}
	for partition in partitions {
		out << partition
	}
	return out
}

// pf_overload_signature_newlines_getter ports buildOverloadSignatureNewlinesBetweenValueGetter: the
// newlinesBetweenOverloadSignatures option between two nodes with the same implementation, which
// `implementation_of` has for the overload signatures and for the implementations with some.
fn pf_overload_signature_newlines_getter(implementation_of map[int]int, options map[string]json2.Any) PfNewlinesGetter {
	newlines_between_overload_signatures := pf_newlines_value(options['newlinesBetweenOverloadSignatures'] or {
		json2.Any('ignore')
	})
	return fn [implementation_of, newlines_between_overload_signatures] (computed f64, left PfSortingNode, right PfSortingNode) f64 {
		if left_implementation := implementation_of[left.node] {
			if right_implementation := implementation_of[right.node] {
				if left_implementation == right_implementation {
					return newlines_between_overload_signatures
				}
			}
		}
		return computed
	}
}
