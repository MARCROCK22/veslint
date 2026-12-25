module rules

import estree
import time
import treesitter { node_start }

// Port of the `unicorn/prefer-hoisting-branch-code` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its fix and its suggestion.

const unphbc_messages = {
	'prefer-hoisting-branch-code/start':      'These branches start with the same code. Move it before the `if` statement.'
	'prefer-hoisting-branch-code/end':        'These branches end with the same code. Move it after the `if` statement.'
	'prefer-hoisting-branch-code/suggestion': 'Move the shared code out of the branches.'
}

// UnphbcShared is the code all the branches of a chain share at one side: `count` statements.
struct UnphbcShared {
	statement int   // the `if`
	blocks    []int // the blocks of the branches
	bodies    [][]int
	count     int
	is_start  bool
}

// moved are the shared statements of a branch.
fn (x UnphbcShared) moved(body []int) []int {
	return if x.is_start { body[..x.count] } else { body[body.len - x.count..] }
}

// removal_range ports getRemovalRange: the shared statements and the gap up to the code that stays.
fn (x UnphbcShared) removal_range(t &estree.EsTree, body []int) UnbRange {
	return if x.is_start {
		UnbRange{t.nodes[body[0]].start, t.nodes[body[x.count]].start}
	} else {
		UnbRange{t.nodes[body[body.len - x.count - 1]].end, t.nodes[body.last()].end}
	}
}

// unphbc_blocks ports getBranchBlocks: the blocks of a chain with a final `else`, none if it has no
// `else` or if a branch is not a block.
fn unphbc_blocks(t &estree.EsTree, statement int) []int {
	mut out := []int{}
	mut node := statement
	for un_is_type(t, node, .if_statement) {
		out << t.node(node, .consequent) or { return [] }
		node = t.node(node, .alternate) or { return [] }
	}
	out << node
	return if out.all(t.typ(it) == .block_statement) { out } else { [] }
}

// unphbc_all_same: the statements at the place are the same in all the branches. The place is counted
// from the end with `from_end`.
fn (c &Checker) unphbc_all_same(t &estree.EsTree, tokens &SourceTokens, bodies [][]int, place int, from_end bool) bool {
	first := bodies[0][if from_end { bodies[0].len - 1 - place } else { place }]
	for body in bodies {
		if !c.unc_is_same_statement(t, tokens, body[if from_end {
			body.len - 1 - place
		} else {
			place
		}],
			first) {
			return false
		}
	}
	return true
}

// unphbc_can_move_before_conditions ports canMoveBeforeConditions.
fn unphbc_can_move_before_conditions(t &estree.EsTree, statement int) bool {
	mut node := statement
	for un_is_type(t, node, .if_statement) {
		if unconditions_has_effect(t, t.node(node, .test) or { return true }) {
			return false
		}
		node = t.node(node, .alternate) or { return true }
	}
	return true
}

// unphbc_has_comment_hazard ports hasCommentHazard: the fix would drop a comment, or leave it away from
// its code.
fn unphbc_has_comment_hazard(t &estree.EsTree, tokens &SourceTokens, x UnphbcShared) bool {
	start, end := t.nodes[x.statement].start, t.nodes[x.statement].end
	if x.is_start {
		gap_start := if token := tokens.before(start, false) { token.end } else { 0 }
		if un_has_comment_in_range(tokens, gap_start, start) {
			return true
		}
	} else {
		comments := tokens.comments_after(end)
		if comments.len > 0 && un_same_line(t, comments[0].start, end) {
			return true
		}
	}
	for i, body in x.bodies {
		block := t.nodes[x.blocks[i]]
		gap := if x.is_start {
			UnbRange{block.start + 1, t.nodes[body[0]].start}
		} else {
			UnbRange{t.nodes[body.last()].end, block.end - 1}
		}
		removed := x.removal_range(t, body)
		if un_has_comment_in_range(tokens, gap.start, gap.end)
			|| un_has_comment_in_range(tokens, removed.start, removed.end) {
			return true
		}
	}
	return false
}

// unphbc_has_local_hazard ports hasBranchLocalHazard: the shared code uses a declaration of the branch
// that does not move with it, or would run after a resource of the branch is disposed.
fn (mut c Checker) unphbc_has_local_hazard(root C.vt_node, t &estree.EsTree, block int, body []int, x UnphbcShared) bool {
	tree := c.scope_tree(root)
	scopes := tree.scopes_of_block(t.ts_node(block) or { return false }) or { return false }
	if scopes.len == 0 {
		return false
	}
	moved := x.moved(body)
	start, end := t.nodes[moved[0]].start, t.nodes[moved.last()].end
	for v in tree.scopes[scopes.last()].variables {
		variable := tree.variables[v]
		if variable.defs.len == 0 {
			continue
		}
		name := node_start(variable.defs[0].name)
		if name >= start && name <= end {
			continue
		}
		if !x.is_start {
			if declarator := c.es_index_of(t, variable.defs[0].node) {
				if unc_is_using_declaration(t, t.nodes[declarator].parent) {
					return true
				}
			}
		}
		for reference in variable.references {
			at := node_start(tree.references[reference].identifier)
			if at >= start && at <= end {
				return true
			}
		}
	}
	return false
}

// unphbc_fixes ports createHoistFix.
fn (c &Checker) unphbc_fixes(t &estree.EsTree, tokens &SourceTokens, x UnphbcShared) []Fix {
	start, end := t.nodes[x.statement].start, t.nodes[x.statement].end
	indent := c.un_indent_string(t, x.statement)
	moved := x.moved(x.bodies[0])
	text := un_reindent_text(c.src[t.nodes[moved[0]].start..t.nodes[moved.last()].end], c.un_indent_string(t,
		moved[0]), indent)
	mut fixes := []Fix{}
	if x.is_start {
		semicolon := if c.unb_needs_semicolon(t, tokens, tokens.before(start, false), text) {
			';'
		} else {
			''
		}
		fixes << fix_insert_at(start, semicolon + text + c.unb_linebreak() + indent)
	} else {
		mut semicolon := ''
		if after := tokens.after(end, false) {
			if c.unb_needs_semicolon(t, tokens, un_last_token(t, tokens, moved.last()), c.token_text(after)) {
				semicolon = ';'
			}
		}
		fixes << fix_insert_at(end, c.unb_linebreak() + indent + text + semicolon)
	}
	for body in x.bodies {
		range := x.removal_range(t, body)
		fixes << fix_remove_range(range.start, range.end)
	}
	return fixes
}

// unphbc_problem ports getDirectionProblem.
fn (mut c Checker) unphbc_problem(root C.vt_node, t &estree.EsTree, tokens &SourceTokens, x UnphbcShared) Finding {
	moved := x.moved(x.bodies[0])
	finding := Finding{
		stmt:       c.position_range(t.nodes[moved[0]].start, t.nodes[moved.last()].end)
		message_id: if x.is_start {
			'prefer-hoisting-branch-code/start'
		} else {
			'prefer-hoisting-branch-code/end'
		}
	}
	parent := t.nodes[x.statement].parent
	is_in_list := unb_is_in_program(t, x.statement) || (parent >= 0
		&& t.typ(parent) in [.block_statement, .static_block, .switch_case])
	if !is_in_list || moved.any(unexits_has_direct_block_scoped_declaration(t, it)
		|| un_has_multiline_token(t, tokens, it)) || unphbc_has_comment_hazard(t, tokens, x) {
		return finding
	}
	for i, body in x.bodies {
		if c.unphbc_has_local_hazard(root, t, x.blocks[i], body, x) {
			return finding
		}
	}
	fixes := c.unphbc_fixes(t, tokens, x)
	// The code at the start would run before the conditions.
	return if !x.is_start || (unphbc_can_move_before_conditions(t, x.statement)
		&& moved.all(t.typ(it) == .expression_statement && !unconditions_has_effect(t, it))) {
		c.unarrays2_with_fixes(finding, fixes)
	} else {
		c.unarrays2_with_suggestion(finding, 'prefer-hoisting-branch-code/suggestion', map[string]string{},
			fixes)
	}
}

fn (mut c Checker) lint_unicorn_prefer_hoisting_branch_code(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .if_statement || unc_is_else_if(t, node) {
			continue
		}
		stats.checked++
		blocks := unphbc_blocks(t, node)
		if blocks.len == 0 {
			continue
		}
		bodies := blocks.map(t.list(it, .body) or { []int{} })
		mut shortest := bodies[0].len
		for body in bodies {
			shortest = if body.len < shortest { body.len } else { shortest }
		}
		mut leading := 0
		for leading < shortest && c.unphbc_all_same(t, tokens, bodies, leading, false) {
			leading++
		}
		mut trailing := 0
		for leading + trailing < shortest
			&& c.unphbc_all_same(t, tokens, bodies, trailing, true) {
			trailing++
		}
		// Every branch keeps a statement of its own.
		if leading + trailing >= shortest {
			continue
		}
		shared := UnphbcShared{
			statement: node
			blocks:    blocks
			bodies:    bodies
		}
		if leading > 0 {
			findings << c.unphbc_problem(root, t, tokens, UnphbcShared{
				...shared
				count:    leading
				is_start: true
			})
		}
		if trailing > 0 {
			findings << c.unphbc_problem(root, t, tokens, UnphbcShared{
				...shared
				count: trailing
			})
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
