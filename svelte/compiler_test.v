module svelte

fn test_compile_basic() {
	ast := compile_parse('<div class="a {b}">x &amp; {c}</div>') or { panic(err) }
	assert ast.fragments[ast.fragment].len == 1
	div := ast.nodes[ast.fragments[ast.fragment][0]]
	assert div.typ == .regular_element
	assert div.name == 'div'
	assert div.end == 36
	kids := ast.fragments[div.fragment]
	assert ast.nodes[kids[0]].data == 'x & '
	ex := ast.exprs[ast.nodes[kids[1]].expression]
	assert ex.kind == .identifier && ex.start == 28 && ex.end == 29
}

// The case of a name is that of JavaScript: a letter without case, or one in title case, does not start
// a component (the names that do are in tests/rules/svelte/valid-compile/unicode-component).
fn test_component_names() {
	for name in ['É', 'Ǆ', 'ª.b', 'é.É', '𝓐.b'] {
		_ = compile_parse('<${name} />') or {
			assert false, '${name}: ${err}'
			continue
		}
	}
	for name in ['é', '_foo.bar', '漢', 'ǅ'] {
		_ = compile_parse('<${name} />') or {
			assert err.msg().contains('Expected a valid element or component name'), '${name}: ${err}'
			continue
		}
		assert false, name
	}
}
