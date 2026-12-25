module rules

import estree
import time

// Port of the `no-unused-private-class-members` rule of ESLint 10.17.0 (it has no options), with its
// suggestion; typescript-eslint's rule of the same name, which also looks at the `private` members, is in
// no_unused_private_class_members.v.

const cenupcm_messages = {
	'unusedPrivateClassMember':       "'{{classMemberName}}' is defined but never used."
	'removeUnusedPrivateClassMember': "Remove unused private class member '{{classMemberName}}'."
}

// CenupcmMember is a `#name` of a class: the last member declared with it.
struct CenupcmMember {
	node        int
	is_accessor bool // a getter or a setter
mut:
	has_reference bool
	is_used       bool
}

fn (mut c Checker) lint_core_no_unused_private_class_members(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	if !c.src.contains('#') {
		return findings
	}
	t := c.es_tree(root, abs_path) or { return findings }
	// The classes around the node, the innermost one last.
	mut classes := []map[string]CenupcmMember{}
	for step in t.steps() {
		node := step.node
		if t.typ(node) == .class_body {
			if !step.leave {
				classes << cenupcm_members(t, node)
				continue
			}
			for name, member in classes.pop() {
				stats.checked++
				if !member.is_used {
					findings << c.cenupcm_finding(t, name, member)!
				}
			}
		} else if t.typ(node) == .private_identifier && !step.leave {
			name := ceu_name(t, node)
			for i := classes.len - 1; i >= 0; i-- {
				mut member := classes[i][name] or { continue }
				if !member.is_used && t.typ(ceu_parent(t, node)) !in [
					.property_definition,
					.method_definition,
				] {
					member.has_reference = true
					member.is_used = member.is_accessor || cenupcm_is_read(t, node)
					classes[i][name] = member
				}
				break
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// cenupcm_members are the private members of a class (an `accessor` is not one of them).
fn cenupcm_members(t &estree.EsTree, body int) map[string]CenupcmMember {
	mut members := map[string]CenupcmMember{}
	for node in t.list(body, .body) or { []int{} } {
		key := ceu_child(t, node, .key)
		if t.typ(node) in [.property_definition, .method_definition]
			&& ceu_is_type(t, key, .private_identifier) {
			members[ceu_name(t, key)] = CenupcmMember{
				node:        node
				is_accessor: t.typ(node) == .method_definition
					&& ceu_text(t, node, .kind) in ['get', 'set']
			}
		}
	}
	return members
}

// cenupcm_is_read ports what the listener of PrivateIdentifier asks of a use of a field or a method.
fn cenupcm_is_read(t &estree.EsTree, node int) bool {
	member := ceu_parent(t, node)
	wrapping := ceu_parent(t, member)
	if wrapping < 0 {
		return true
	}
	outer := ceu_parent(t, wrapping)
	match t.typ(wrapping) {
		// isWriteOnlyAssignment: `this.#x += 1` is a read unless its value is discarded.
		.assignment_expression {
			return ceu_child(t, wrapping, .left) != member
				|| (ceu_text(t, wrapping, .operator) != '='
					&& !ceu_is_type(t, outer, .expression_statement))
		}
		.for_in_statement, .for_of_statement, .assignment_pattern {
			return ceu_child(t, wrapping, .left) != member
		}
		.update_expression {
			return !ceu_is_type(t, outer, .expression_statement)
		}
		.property {
			return !ceu_is_type(t, outer, .object_pattern)
				|| ceu_child(t, wrapping, .value) != member
		}
		.rest_element, .array_pattern {
			return false
		}
		else {
			return true
		}
	}
}

fn (mut c Checker) cenupcm_finding(t &estree.EsTree, name string, member CenupcmMember) !Finding {
	data := {
		'classMemberName': '#${name}'
	}
	mut suggestions := []Suggestion{}
	if !member.has_reference {
		tokens := c.un_tokens(t)
		start := t.nodes[member.node].start
		end := t.nodes[member.node].end
		from, to := cenupcm_removal_range(t, tokens, start, end)
		mut fixes := [fix_remove_range(from, to)]
		// getSemicolonInsertionToken.
		if next := tokens.after(end, false) {
			ts := t.ts_node(member.node) or { t.nodes[t.root].ts }
			if c.can_continue_expression_in_class_body(next)
				&& c.eslint_needs_preceding_semicolon(ts, start) {
				if previous := tokens.before(start, false) {
					fixes << fix_insert_at(previous.end, ';')
				}
			}
		}
		ok, suggestion := c.suggestion('removeUnusedPrivateClassMember', data, fixes)!
		if ok {
			suggestions << suggestion
		}
	}
	return Finding{
		stmt:        c.es_tree_position(t, ceu_child(t, member.node, .key))
		message_id:  'unusedPrivateClassMember'
		data:        data
		suggestions: suggestions
	}
}

// cenupcm_starts_on_own_line ports startsOnOwnLine for what starts at `start`.
fn cenupcm_starts_on_own_line(t &estree.EsTree, tokens &SourceTokens, start int) bool {
	previous := tokens.before(start, true) or { return true }
	return t.line_of(previous.end) != t.line_of(start)
}

// cenupcm_removal_range ports getMemberRemovalRange: the member with the comments on the lines above it
// and after it on its line, or its whole line when nothing else is there.
fn cenupcm_removal_range(t &estree.EsTree, tokens &SourceTokens, node_start int, node_end int) (int, int) {
	start_line := t.line_of(node_start)
	end_line := t.line_of(node_end)
	previous := tokens.before(node_start, false) or { return node_start, node_end }
	next_token := tokens.after(node_end, false) or { return node_start, node_end }
	previous_on_line := t.line_of(previous.end) == start_line
	shares_line := previous_on_line || t.line_of(next_token.start) == end_line
	// getLeadingComments: those after the last one that shares its line or is apart from what follows.
	before := tokens.comments_before(node_start)
	mut first := before.len
	for first > 0 {
		comment := before[first - 1]
		next_start := if first < before.len { before[first].start } else { node_start }
		if !cenupcm_starts_on_own_line(t, tokens, comment.start)
			|| t.line_of(next_start) - t.line_of(comment.end) > 1 {
			break
		}
		first--
	}
	// getTrailingComments.
	mut last_end := node_end
	if !shares_line {
		for comment in tokens.comments_after(node_end) {
			if t.line_of(comment.start) == end_line {
				last_end = comment.end
			}
		}
	}
	next := tokens.after(last_end, true) or { return node_start, last_end }
	next_on_new_line := t.line_of(next.start) > t.line_of(last_end)
	next_line_start := t.line_starts[t.line_of(next.start)]
	if first < before.len && !shares_line {
		comment_start := before[first].start
		if next_on_new_line {
			return t.line_starts[t.line_of(comment_start)], next_line_start
		}
		return comment_start, next.start
	}
	if cenupcm_starts_on_own_line(t, tokens, node_start) && next_on_new_line {
		return t.line_starts[start_line], next_line_start
	}
	if previous_on_line {
		return previous.end, last_end
	}
	if t.line_of(next.start) == t.line_of(last_end) {
		return node_start, next.start
	}
	return node_start, last_end
}
