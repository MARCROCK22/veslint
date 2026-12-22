module react_compiler

import estree
import strings

// dump_babel is the tree of a file as text, with the scopes and what every name is bound to, for
// tests/react-compiler/babel_diff.mjs. An error: the compiler gets no tree.
pub fn dump_babel(t &estree.EsTree) !string {
	file := babel_file(t, false)!
	crawl(file)!
	mut out := strings.new_builder(t.src.len * 4)
	dump_babel_node(unsafe { file.get(.program) }, 'program', 0, mut out)
	return out.str()
}

fn dump_babel_node(n &Node, key string, depth int, mut out strings.Builder) {
	for _ in 0 .. depth {
		out.write_u8(` `)
	}
	out.write_string('${key} ${n.typ.name()} ${dump_loc(n.loc)}')
	for attribute in [n.name, n.operator, n.kind] {
		if attribute != '' {
			out.write_string(' ${attribute}')
		}
	}
	match n.typ {
		.string_literal, .jsx_text, .directive_literal, .big_int_literal, .reg_exp_literal {
			out.write_string(' ${json_string(n.str)}')
		}
		.template_element {
			out.write_string(' ${if n.has_cooked { json_string(n.str) } else { 'null' }} ${json_string(n.raw)}')
		}
		.numeric_literal {
			out.write_string(' ${js_number_string(n.num)}')
		}
		.boolean_literal {
			out.write_string(' ${n.value}')
		}
		else {}
	}
	if n.typ == .reg_exp_literal && n.raw != '' {
		out.write_string(' ${n.raw}')
	}
	for name, flag in {
		'computed':  n.computed
		'static':    n.static_
		'async':     n.async
		'generator': n.generator
		'optional':  n.optional
		'prefix':    n.prefix
		'shorthand': n.shorthand
		'delegate':  n.delegate
		'await':     n.await_
	} {
		if flag {
			out.write_string(' +${name}')
		}
	}
	if n.typ in [.identifier, .jsx_identifier] && n.is_referenced_identifier() {
		binding := unsafe { n.scope_of().get_binding(n.name) }
		out.write_string(if isnil(binding) {
			' => global'
		} else {
			' => ${binding.kind.text()} ${dump_loc(binding.identifier.loc)}'
		})
	}
	if !isnil(n.scope) {
		out.write_string(' {')
		for name, binding in n.scope.bindings {
			out.write_string(' ${name}:${binding.kind.text()}@${dump_loc(binding.identifier.loc)}/${binding.path.typ.name()}')
		}
		out.write_string(' }')
	}
	out.write_u8(`\n`)
	for p in n.props {
		name := key_names[int(p.key)]
		if p.is_list {
			for i, item in p.list {
				if isnil(item) {
					out.write_string(' '.repeat(depth + 1) + '${name}[${i}] null\n')
				} else {
					dump_babel_node(item, '${name}[${i}]', depth + 1, mut out)
				}
			}
		} else if !isnil(p.node) {
			dump_babel_node(p.node, name, depth + 1, mut out)
		}
	}
}

fn dump_loc(loc SourceLocation) string {
	return '${loc.start_line}:${loc.start_column}-${loc.end_line}:${loc.end_column}'
}
