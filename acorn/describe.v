module acorn

import math
import strings

// What the tests and tools/acorn_diff.mjs compare of a text: the tree, or the error.

fn describe_text(s string) string {
	mut b := strings.new_builder(s.len + 2)
	b.write_u8(`"`)
	for c in s.bytes() {
		if c < 0x20 || c >= 0x7f || c == `"` || c == `\\` {
			b.write_string('\\x${c:02x}')
		} else {
			b.write_u8(c)
		}
	}
	b.write_u8(`"`)
	return b.str()
}

// describe_key is the name of a property in acorn's nodes.
fn describe_key(key Key) string {
	words := key.str().trim_right('_').split('_')
	return words[0] + words[1..].map(it.capitalize()).join('')
}

fn (p &Parser) describe_tree(node int, mut b strings.Builder) {
	if node < 0 {
		b.write_string('_')
		return
	}
	n := p.nodes[node]
	b.write_string('(${n.typ} ${n.start} ${n.end}')
	// The plain values by name, and then the children in the order they have in the node.
	mut names := map[string]P{}
	mut children := []P{}
	for prop in n.props {
		match prop.kind {
			.null_ {}
			.node { children << prop }
			.list {
				if prop.key != .attributes || prop.list.len > 0 {
					children << prop
				}
			}
			.boolean {
				if prop.b {
					names[describe_key(prop.key)] = prop
				}
			}
			else {
				if !(prop.key in [.import_kind, .export_kind] && prop.s == 'value'
					&& n.typ in ['ImportSpecifier', 'ExportSpecifier']) {
					names[describe_key(prop.key)] = prop
				}
			}
		}
	}
	mut sorted := names.keys()
	sorted.sort()
	mut props := sorted.map(names[it])
	props << children
	for prop in props {
		b.write_string(' ${describe_key(prop.key)}=')
		match prop.kind {
			.node {
				p.describe_tree(prop.idx, mut b)
			}
			.list {
				b.write_string('[')
				for i, item in prop.list {
					if i > 0 {
						b.write_string(' ')
					}
					p.describe_tree(item, mut b)
				}
				b.write_string(']')
			}
			.str {
				b.write_string(describe_text(prop.s))
			}
			.boolean {
				b.write_string('true')
			}
			.num {
				b.write_string('#${math.f64_bits(prop.n):016x}')
			}
			else {}
		}
	}
	b.write_string(')')
}

// read_as reads the text as `kind` says: the functions of parse_at.v.
fn (mut p Parser) read_as(kind string) !int {
	return match kind {
		'program' { p.parse_program()! }
		'expression' { p.parse_expression_at(false)! }
		'each' { p.parse_expression_at(true)! }
		'statement' { p.parse_statement_at()! }
		'pattern' { p.parse_pattern_at()! }
		'annotation' { p.parse_type_annotation_at()! }
		'type_parameters' { p.parse_type_parameters_at()! }
		else { p.parse_parameters_at()! }
	}
}

// describe is what a text reads as: `error <byte or none> <message>`, or the tree, `(Type start end
// key=value …)`, without what is false or null, with the plain values by name and then the children as
// they are in the node, and then the comments. `kind` is one of the functions of parse_at.v.
pub fn describe(kind string, text string, ts bool) string {
	mut p := new_parser(text, 0, ts, [])
	node := p.read_as(kind) or {
		pos := if err is SyntaxError { err.pos } else { no_pos }
		return 'error ${if pos == no_pos { 'none' } else { pos.str() }} ${describe_text(err.msg())}'
	}
	mut b := strings.new_builder(text.len * 8)
	p.describe_tree(node, mut b)
	for c in p.comments {
		b.write_string(' ${if c.block { 'Block' } else { 'Line' }} ${c.start} ${c.end} ${describe_text(c.value)}')
	}
	return b.str()
}
