module acorn

// What the Svelte compiler does with the tree acorn gives: its comments put on the nodes
// (add_comments of phases/1-parse/acorn.js) and the parentheses taken out (remove_parens).

// children are the child nodes in the order of the object's keys (the properties of a node are in
// it), as zimmerframe's walk visits them.
fn (p &Parser) children(node int) []int {
	mut out := []int{}
	for q in p.nodes[node].props {
		if q.kind == .node {
			out << q.idx
		} else if q.kind == .list {
			for item in q.list {
				if item >= 0 {
					out << item
				}
			}
		}
	}
	return out
}

// add_comments puts the comments of what was read on the nodes of the tree: one before a node is one
// of its `leading`, one after it, on its line up to `,` or `)`, its `trailing`. Their indexes are those
// of `comments` plus `comments_before`.
pub fn (mut p Parser) add_comments(root int) {
	if p.comments.len == 0 {
		return
	}
	rest := p.comments_of(root, -1, 0)
	if rest < p.comments.len
		&& (p.comments[rest].start >= p.nodes[root].end || p.nodes[root].typ == 'Program') {
		for k in rest .. p.comments.len {
			p.nodes[root].trailing << p.comments_before + k
		}
	}
}

// comments_of gives the comments from `from` on to `node` and what is in it; the first one left.
fn (mut p Parser) comments_of(node int, parent int, from int) int {
	mut next := from
	for next < p.comments.len && p.comments[next].start < p.nodes[node].start {
		p.nodes[node].leading << p.comments_before + next
		next++
	}
	for child in p.children(node) {
		next = p.comments_of(child, node, next)
	}
	if next == p.comments.len {
		return next
	}
	end := p.nodes[node].end
	if parent >= 0 && end == p.nodes[parent].end {
		return next
	}
	siblings := match p.type_of(parent) {
		'BlockStatement', 'Program' { p.list(parent, .body) }
		'ArrayExpression' { p.list(parent, .elements) }
		'ObjectExpression' { p.list(parent, .properties) }
		else { []int{} }
	}
	if siblings.len > 0 && siblings.last() == node {
		// There can be several comments after the last node of a block.
		for next < p.comments.len && p.comments[next].start < p.nodes[parent].end {
			p.nodes[node].trailing << p.comments_before + next
			next++
		}
	} else if end <= p.comments[next].start
		&& p.input[end..p.comments[next].start].bytes().all(it in [`,`, `)`, ` `, `\t`]) {
		p.nodes[node].trailing = [p.comments_before + next]
		next++
	}
	return next
}

// remove_parens takes the ParenthesizedExpressions out of a tree: the node in its place, with their
// comments.
pub fn (mut p Parser) remove_parens(node int) int {
	if !p.parenthesized || node < 0 {
		return node
	}
	if p.nodes[node].typ == 'ParenthesizedExpression' {
		inner := p.remove_parens(p.get(node, .expression))
		mut leading := p.nodes[node].leading.clone()
		leading << p.nodes[inner].leading
		p.nodes[inner].leading = leading
		p.nodes[inner].trailing << p.nodes[node].trailing
		return inner
	}
	for k in 0 .. p.nodes[node].props.len {
		q := p.nodes[node].props[k]
		if q.kind == .node {
			p.nodes[node].props[k].idx = p.remove_parens(q.idx)
		} else if q.kind == .list {
			mut list := []int{cap: q.list.len}
			for item in q.list {
				list << p.remove_parens(item)
			}
			p.nodes[node].props[k].list = list
		}
	}
	return node
}

// typescript tells what of acorn-typescript's own a tree has: a node of TypeScript, and the type cast
// `(a: T)` of Flow, which TypeScript does not have.
pub fn (p &Parser) typescript(node int) (bool, bool) {
	if node < 0 {
		return false, false
	}
	typ := p.nodes[node].typ
	mut ts := typ.starts_with('TS')
	mut cast := typ == 'TSTypeCastExpression'
	for child in p.children(node) {
		child_ts, child_cast := p.typescript(child)
		ts = ts || child_ts
		cast = cast || child_cast
	}
	return ts, cast
}

// comment_value is the value the compiler keeps of a comment: a block one of several lines loses the
// indentation of its first line at the start of each.
pub fn comment_value(input string, comment Comment) string {
	value := comment.value
	if !comment.block || !value.contains('\n') {
		return value
	}
	line := (input[..comment.start].last_index_u8(`\n`)) + 1
	mut end := line
	for end < input.len && (input[end] == ` ` || input[end] == `\t`) {
		end++
	}
	indentation := input[line..end]
	if indentation == '' {
		return value
	}
	mut out := []u8{cap: value.len}
	mut i := 0
	for i < value.len {
		// `^` with the flag m: the start, and after each line terminator.
		if (i == 0 || is_after_line_break(value, i)) && starts_at(value, i, indentation) {
			i += indentation.len
			// The next match starts where this one ends, which is no start of a line.
			if i >= value.len {
				break
			}
		}
		out << value[i]
		i++
	}
	return out.bytestr()
}

fn is_after_line_break(s string, i int) bool {
	return s[i - 1] == `\n` || s[i - 1] == `\r` || (i >= 3 && new_line_len(s, i - 3) == 3)
}

// take_back_assertion undoes the `as` that TypeScript took of the expression of an `{#each}` block
// (`{#each a as b}`): the expression without the assertion at its end, and where the assertion's type
// starts (-1: there is none).
pub fn (mut p Parser) take_back_assertion(expression int) (int, int) {
	node, assertion := p.without_assertion(expression, p.nodes[expression].end)
	if assertion < 0 {
		return expression, -1
	}
	p.nodes[node].end = p.nodes[p.get(assertion, .expression)].end
	return node, p.nodes[p.get(assertion, .type_annotation)].start
}

fn (mut p Parser) without_assertion(node int, end int) (int, int) {
	if p.nodes[node].typ == 'TSAsExpression' && p.nodes[node].end == end {
		return p.get(node, .expression), node
	}
	for k in 0 .. p.nodes[node].props.len {
		q := p.nodes[node].props[k]
		if q.kind == .node {
			child, assertion := p.without_assertion(q.idx, end)
			if assertion >= 0 {
				p.nodes[node].props[k].idx = child
				return node, assertion
			}
		} else if q.kind == .list {
			for i, item in q.list {
				if item < 0 {
					continue
				}
				child, assertion := p.without_assertion(item, end)
				if assertion >= 0 {
					mut list := q.list.clone()
					list[i] = child
					p.nodes[node].props[k].list = list
					return node, assertion
				}
			}
		}
	}
	return node, -1
}
