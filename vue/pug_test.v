module vue

// Unit tests of the port of vue-eslint-parser-template-tokenizer-pug 1.0.0 and of pug-lexer 5.0.1.
// tools/vue_parse_diff.mjs compares whole documents (tests/vue/pug*.vue) with the real tokenizer.

fn parse_pug(template string) &Document {
	parsers := new_parsers() or { panic(err) }
	defer {
		parsers.close()
	}
	options := Options{
		pug_langs: ['pug']
	}
	return parse_sfc_with('<template lang="pug">\n${template}\n</template>\n', options, parsers) or {
		panic(err)
	}
}

// pug_element is the first element with a name, or -1.
fn pug_element(d &Document, name string) int {
	for i, n in d.nodes {
		if n.typ == .v_element && n.name == name {
			return i
		}
	}
	return -1
}

fn test_pug_is_only_read_with_its_tokenizer() {
	src := '<template lang="pug">\ndiv\n</template>'
	plain := parse_sfc(src) or { panic(err) }
	assert plain.template_body == -1
	parsers := new_parsers() or { panic(err) }
	defer {
		parsers.close()
	}
	other := parse_sfc_with(src, Options{
		other_tokenizers: {
			'pug': './my-tokenizer.mjs'
		}
	}, parsers) or { panic(err) }
	assert other.template_body == -1
	assert other.unread_template == './my-tokenizer.mjs'
	read := parse_pug('div')
	assert read.template_body >= 0
	assert pug_element(read, 'div') >= 0
}

fn test_pug_nests_by_indentation() {
	d := parse_pug('ul\n  li\n    a\n  li\np')
	ul := pug_element(d, 'ul')
	assert d.nodes[ul].children.filter(d.nodes[it].typ == .v_element).map(d.nodes[it].name) == [
		'li',
		'li',
	]
	p := pug_element(d, 'p')
	assert d.nodes[p].parent == d.nodes[ul].parent
}

fn test_pug_directives() {
	d := parse_pug('my-item.a#b(v-for="x in y" :key="x.id" @click.once="go(x)")')
	item := pug_element(d, 'my-item')
	assert item >= 0
	directives := d.nodes[d.nodes[item].start_tag].attributes.filter(d.nodes[it].directive)
	assert directives.map(d.nodes[d.nodes[d.nodes[it].key].dir_name].name) == ['for', 'bind', 'on']
}

fn test_pug_interpolation_of_text() {
	d := parse_pug('p Hello {{ name }}!')
	p := pug_element(d, 'p')
	assert d.nodes[p].children.map(d.nodes[it].typ) == [NodeType.v_text, .v_expression_container,
		.v_text]
}

// The `loc` of a mustache that ends with its line ends one column before the next line; that of the element
// around it, whose end tag is there too, does not.
fn test_pug_end_of_a_mustache_at_the_end_of_a_line() {
	d := parse_pug('p {{ a }}\nb {{ c }} d')
	p, b := &d.nodes[pug_element(d, 'p')], &d.nodes[pug_element(d, 'b')]
	late, inner := &d.nodes[p.children[0]], &d.nodes[b.children[0]]
	assert d.end_loc(late.start, late.end) == Loc{d.loc(late.end).line + 1, -1}
	assert d.end_loc(p.start, p.end) == d.loc(p.end)
	assert d.end_loc(inner.start, inner.end) == d.loc(inner.end)
}

// The errors of pug-lexer are errors of the document; what it throws without a code is a crash of
// ESLint, a parsing error of the file.
fn test_pug_lexer_errors() {
	for template in ['div(', 'a(b', 'div\n   p\n  b', 'include'] {
		d := parse_pug(template)
		assert d.crash == '', template
		assert d.errors.len > 0, template
	}
	for template in ['div', 'a(b=c)', '| text', ''] {
		d := parse_pug(template)
		assert d.crash == '', template
		assert d.errors.len == 0, template
	}
}
