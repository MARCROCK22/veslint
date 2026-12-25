module rules

import estree
import json2
import jsregexp
import time

// Port of the `sort-imports` rule of ESLint 10.17.0.

const simp_messages = {
	'sortImportsAlphabetically': 'Imports should be sorted alphabetically.'
	'sortMembersAlphabetically': "Member '{{memberName}}' of the import declaration should be sorted alphabetically."
	'unexpectedSyntaxOrder':     "Expected '{{syntaxA}}' syntax before '{{syntaxB}}' syntax."
}

const simp_syntaxes = ['none', 'all', 'multiple', 'single']

struct SimpOptions {
	allow_separated_groups  bool
	ignore_case             bool
	ignore_declaration_sort bool
	ignore_member_sort      bool
	syntax_order            []string
}

fn simp_options(options []json2.Any) !SimpOptions {
	o := option_object(sort_imports, options, ['allowSeparatedGroups', 'ignoreCase',
		'ignoreDeclarationSort', 'ignoreMemberSort', 'memberSyntaxSortOrder'])!
	order := if 'memberSyntaxSortOrder' in o.values {
		o.string_list('memberSyntaxSortOrder')!
	} else {
		simp_syntaxes
	}
	if order.len != simp_syntaxes.len || simp_syntaxes.any(it !in order) {
		return error('option `memberSyntaxSortOrder` of `${sort_imports}` must have "none", "all", "multiple" and "single"')
	}
	return SimpOptions{
		allow_separated_groups:  o.bool_value('allowSeparatedGroups')!
		ignore_case:             o.bool_value('ignoreCase')!
		ignore_declaration_sort: o.bool_value('ignoreDeclarationSort')!
		ignore_member_sort:      o.bool_value('ignoreMemberSort')!
		syntax_order:            order
	}
}

// sortable is the local name of a specifier as the rule compares it, in UTF-16 units.
fn (o &SimpOptions) sortable(t &estree.EsTree, specifier int) []u16 {
	name := utf16_units(unnames_name(t, cna_child(t, specifier, .local)))
	return if o.ignore_case { jsregexp.js_to_lower(name) } else { name }
}

// group is getMemberParameterGroupIndex.
fn (o &SimpOptions) group(t &estree.EsTree, specifiers []int) int {
	syntax := if specifiers.len == 0 {
		'none'
	} else if t.typ(specifiers[0]) == .import_namespace_specifier {
		'all'
	} else if specifiers.len == 1 {
		'single'
	} else {
		'multiple'
	}
	return o.syntax_order.index(syntax)
}

fn (mut c Checker) lint_sort_imports(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	o := simp_options(c.rule_options(sort_imports))!
	file := c.cna_file(root, abs_path) or { return findings }
	t := file.t
	mut previous := -1
	for step in file.steps {
		node := step.node
		if step.leave || t.typ(node) != .import_declaration {
			continue
		}
		stats.checked++
		specifiers := t.list(node, .specifiers) or { []int{} }
		if !o.ignore_declaration_sort {
			if previous >= 0 && o.allow_separated_groups
				&& c.cna_line(t, t.nodes[node].start) - c.cna_line(t, t.nodes[previous].end) > 1 {
				previous = -1
			}
			if previous >= 0 {
				before := t.list(previous, .specifiers) or { []int{} }
				group := o.group(t, specifiers)
				group_before := o.group(t, before)
				if group < group_before {
					findings << Finding{
						stmt:       c.es_tree_position(t, node)
						message_id: 'unexpectedSyntaxOrder'
						data:       {
							'syntaxA': o.syntax_order[group]
							'syntaxB': o.syntax_order[group_before]
						}
					}
				} else if group == group_before && specifiers.len > 0 && before.len > 0
					&& units_less(o.sortable(t, specifiers[0]), o.sortable(t, before[0])) {
					findings << Finding{
						stmt:       c.es_tree_position(t, node)
						message_id: 'sortImportsAlphabetically'
					}
				}
			}
			previous = node
		}
		if !o.ignore_member_sort {
			if finding := c.simp_check_members(file, o, specifiers.filter(t.typ(it) == .import_specifier)) {
				findings << finding
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// simp_check_members reports the first member that is not in order.
fn (c &Checker) simp_check_members(file &CnaFile, o &SimpOptions, members []int) ?Finding {
	t := file.t
	sortable := members.map(o.sortable(t, it))
	mut unsorted := 1
	for unsorted < members.len && !units_less(sortable[unsorted], sortable[unsorted - 1]) {
		unsorted++
	}
	if unsorted >= members.len {
		return none
	}
	// With comments among the members, they are not moved.
	has_comments := members.any(file.tokens.comments_before(t.nodes[it].start).len > 0
		|| file.tokens.comments_after(t.nodes[it].end).len > 0)
	mut text := ''
	if !has_comments {
		for index, i in svars_sort(sortable) {
			text += file.src[t.nodes[members[i]].start..t.nodes[members[i]].end]
			if index < members.len - 1 {
				text += file.src[t.nodes[members[index]].end..t.nodes[members[index + 1]].start]
			}
		}
	}
	return Finding{
		stmt:       c.es_tree_position(t, members[unsorted])
		message_id: 'sortMembersAlphabetically'
		data:       {
			'memberName': unnames_name(t, cna_child(t, members[unsorted], .local))
		}
		has_fix:    !has_comments
		fix:        fix_replace_range(t.nodes[members[0]].start, t.nodes[members[members.len - 1]].end,
			text)
	}
}
