module rules

import estree
import json2
import time

// Port of the `unicorn/consistent-class-member-order` rule of eslint-plugin-unicorn 81.0.2: the first
// class member that comes after a group it should come before.

const unccm_messages = {
	'consistent-class-member-order':            'Expected {{current}} to come before {{previous}}.'
	'consistent-class-member-order-suggestion': 'Reorder class members by group.'
}

const unccm_groups = ['static-field', 'static-block', 'static-method', 'private-field', 'public-field',
	'constructor', 'private-method', 'public-method']

const unccm_field_types = [estree.NodeType.accessor_property, .property_definition,
	.ts_abstract_accessor_property, .ts_abstract_property_definition]

const unccm_method_types = [estree.NodeType.method_definition, .ts_abstract_method_definition]

fn unccm_options(options []json2.Any) ![]string {
	o := option_object(unicorn_consistent_class_member_order, options, ['order'])!
	if 'order' !in o.values {
		return unccm_groups
	}
	order := o.string_list('order')!
	mut seen := map[string]bool{}
	for group in order {
		if group !in unccm_groups || group in seen {
			return error('option `order` of `${unicorn_consistent_class_member_order}` must have each group once')
		}
		seen[group] = true
	}
	if order.len != unccm_groups.len {
		return error('option `order` of `${unicorn_consistent_class_member_order}` must have each group once')
	}
	return order
}

fn (mut c Checker) lint_unicorn_consistent_class_member_order(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	order := unccm_options(c.rule_options(unicorn_consistent_class_member_order))!
	tokens := c.un_tokens(t)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .class_body {
			continue
		}
		stats.checked++
		mut highest_index := -1
		mut highest_member := -1
		for member in unclasses_list(t, node, .body) {
			group := unccm_group(t, member)
			if group == '' {
				continue
			}
			index := order.index(group)
			// Only the first member out of order: the suggestion puts the whole class in order.
			if index < highest_index {
				mut suggestions := []Suggestion{}
				if fix := c.unccm_reorder(t, tokens, node, order) {
					suggestions << Suggestion{
						message_id: 'consistent-class-member-order-suggestion'
						fix:        fix
					}
				}
				findings << Finding{
					stmt:        c.es_tree_position(t, member)
					message_id:  'consistent-class-member-order'
					data:        {
						'current':  c.unccm_description(t, member)
						'previous': c.unccm_description(t, highest_member)
					}
					suggestions: suggestions
				}
				break
			}
			highest_index = index
			highest_member = member
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unccm_group ports getMemberGroup, '' for a member of no group.
fn unccm_group(t &estree.EsTree, member int) string {
	typ := t.typ(member)
	if typ == .static_block {
		return 'static-block'
	}
	is_method := typ in unccm_method_types
	if is_method && unclasses_text(t, member, .kind) == 'constructor' {
		return 'constructor'
	}
	if !is_method && typ !in unccm_field_types {
		return ''
	}
	suffix := if is_method { 'method' } else { 'field' }
	if unclasses_flag(t, member, .static_) {
		return 'static-${suffix}'
	}
	is_private := un_is_type(t, unclasses_child(t, member, .key), .private_identifier)
		|| unclasses_text(t, member, .accessibility) == 'private'
	return if is_private { 'private-${suffix}' } else { 'public-${suffix}' }
}

// unccm_name ports getMemberName, '' for none (an empty name is not shown either).
fn (mut c Checker) unccm_name(t &estree.EsTree, member int) string {
	if t.typ(member) == .static_block || unclasses_text(t, member, .kind) == 'constructor' {
		return ''
	}
	key := unclasses_child(t, member, .key)
	if un_is_type(t, key, .private_identifier) {
		return '#' + unclasses_text(t, key, .name)
	}
	if un_is_type(t, key, .identifier) && !unclasses_flag(t, member, .computed) {
		return unclasses_text(t, key, .name)
	}
	return c.un_property_name_in(t, member) or { '' }
}

// unccm_description ports getMemberDescription.
fn (mut c Checker) unccm_description(t &estree.EsTree, member int) string {
	label := unccm_group(t, member).replace('-', ' ')
	name := c.unccm_name(t, member)
	return if name != '' { '${label} `${name}`' } else { label }
}

// unccm_reordered ports getReorderedMembers: the members by group, none when that could change what
// the class does.
fn unccm_reordered(t &estree.EsTree, members []int, order []string) ?[]int {
	for member in members {
		if unccm_group(t, member) == '' || unclasses_flag(t, member, .computed)
			|| unclasses_has_decorators(t, member) {
			return none
		}
	}
	mut sorted := []int{cap: members.len}
	for group in order {
		sorted << members.filter(unccm_group(t, it) == group)
	}
	// Static fields and static blocks run in the order of the class.
	runs_in_order := fn [t] (member int) bool {
		return unccm_group(t, member) in ['static-field', 'static-block']
	}
	return if members.filter(runs_in_order(it)) == sorted.filter(runs_in_order(it)) {
		sorted
	} else {
		none
	}
}

// unccm_line_leading_text ports getMemberLineLeadingText.
fn (c &Checker) unccm_line_leading_text(t &estree.EsTree, member int) string {
	start := t.nodes[member].start
	return c.src[un_line_start(c.src, start)..start]
}

// unccm_member_start ports getMemberStart: the start of its line when only white space is before it.
fn (c &Checker) unccm_member_start(t &estree.EsTree, member int) int {
	start := t.nodes[member].start
	return if c.unccm_line_leading_text(t, member).runes().all(is_js_space(it)) {
		un_line_start(c.src, start)
	} else {
		start
	}
}

// unccm_reorder ports getSuggestion: the fix that puts the members in order, none when it is not safe.
fn (c &Checker) unccm_reorder(t &estree.EsTree, tokens &SourceTokens, class_body int, order []string) ?Fix {
	members := unclasses_list(t, class_body, .body)
	if members.len == 0
		|| tokens.comments_inside(t.nodes[class_body].start, t.nodes[class_body].end).len > 0 {
		return none
	}
	for member in members {
		if !c.unccm_line_leading_text(t, member).runes().all(is_js_space(it)) {
			return none
		}
	}
	reordered := unccm_reordered(t, members, order)?
	linebreak := c.unb_linebreak()
	mut texts := []string{cap: reordered.len}
	for i, member in reordered {
		mut text := c.src[c.unccm_member_start(t, member)..t.nodes[member].end]
		// A method with one of these names would go on with the initializer of the field.
		if i + 1 < reordered.len && t.typ(member) in unccm_field_types && t.node(member, .value) != none {
			if next := un_first_token(t, tokens, reordered[i + 1], 0) {
				last := un_last_token(t, tokens, member)?
				if c.token_text(next) in ['in', 'instanceof'] && !c.token_is(last, ';') {
					text += ';'
				}
			}
		}
		texts << text
	}
	return fix_replace_range(c.unccm_member_start(t, members[0]), t.nodes[members.last()].end,
		texts.join(linebreak + linebreak))
}
