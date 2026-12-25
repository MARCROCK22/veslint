module css

// The cases of @eslint/css 2.0.1's own tests of its language (tests/languages/css-language.test.js
// and css-source-code.test.js) that are about the text, the tree and the errors of the parser. The
// ones about directive comments are in tests/css-lint. The parser and the matcher are compared with
// css-tree over whole packages of stylesheets by tools/css_diff.mjs.

struct ExpectedError {
	message string
	line    int
	column  int
	offset  int
}

// check_errors checks the number of errors of a text, and some of them.
fn check_errors(source string, count int, expected map[int]ExpectedError) {
	result := parse_style_sheet(source, false)
	assert result.errors.len == count, source
	locator := new_locator(source)
	for i, e in expected {
		found := result.errors[i]
		place := locator.place(found.offset)
		assert ExpectedError{found.message, place.line, place.column, locator.utf16_offset(found.offset)} == e, source
	}
}

fn test_parse() {
	result := parse_style_sheet('a {\n\n}', false)
	assert result.errors.len == 0
	assert result.root.kind == .style_sheet
	assert result.root.children[0].kind == .rule
	assert result.comments.len == 0
}

fn test_parse_errors() {
	check_errors('a { foo; bar: 1! }', 2, {
		0: ExpectedError{'Colon is expected', 1, 8, 7}
		1: ExpectedError{'Identifier is expected', 1, 18, 17}
	})
	check_errors('a {', 1, {
		0: ExpectedError{'Missing closing }', 1, 3, 2}
	})
	check_errors("a { content: 'this\nstring is not properly closed' }", 2, {
		0: ExpectedError{'Missing closing }', 1, 3, 2}
		1: ExpectedError{'Unexpected input', 1, 14, 13}
	})
	check_errors('a { background: url(foo bar.png) }', 1, {
		0: ExpectedError{'Unexpected input', 1, 17, 16}
	})
	check_errors('a { color: red;', 1, {
		0: ExpectedError{'Missing closing }', 1, 3, 2}
	})
	check_errors('a[foo { color: red; }', 3, {
		0: ExpectedError{'Missing closing ]', 1, 2, 1}
	})
	check_errors('@supports (color: red {}', 2, {
		0: ExpectedError{'Missing closing )', 1, 11, 10}
	})
	check_errors('a { width: min(40%, 400px; }', 4, {
		1: ExpectedError{'Missing closing )', 1, 12, 11}
	})
}

fn test_tolerant() {
	for source in ['a { foo; bar: 1! }', 'a { color: red;'] {
		result := parse_style_sheet(source, true)
		assert result.errors.len == 0
		assert result.root.kind == .style_sheet
	}
}

fn test_custom_syntax() {
	value := parse_value('5px')!
	mut standard := new_lexer(none)
	assert standard.match_property('-custom-prop', Operand{ node: value })!.error == .unknown_name
	mut custom := new_lexer(CustomSyntax{
		properties: {
			'-custom-prop': '<length>'
		}
	})
	assert custom.match_property('-custom-prop', Operand{ node: value })!.error == .no_error
}

// The parsers of tailwind-csstree: the classes of an `@apply`, and what each one is made of.
fn test_tailwind() {
	mut syntax := CustomSyntax{
		types:      {
			'tw-any-spacing': "theme(spacing [ '.' <integer> | <tw-theme-number> ])"
		}
		properties: {
			'margin': '<tw-any-spacing>'
		}
	}
	assert syntax.missing_tailwind() == none
	assert !syntax.add_tailwind('atrule.media.parse.prelude')
	for place in ['atrule.apply.parse.prelude', 'atrule.theme.parse.block', 'types.tw-theme-number',
		'scope.Value.theme'] {
		assert syntax.add_tailwind(place)
	}
	assert syntax.missing_tailwind()? == 'TailwindUtilityClass'
	for place in ['node.TailwindUtilityClass.parse', 'node.TailwindThemeKey.parse',
		'node.Declaration.parse'] {
		assert syntax.add_tailwind(place)
	}
	assert syntax.missing_tailwind() == none
	result := parse_tailwind_style_sheet('a { @apply flex !mt-2 hover:focus:p-0.5 w-[1px]! bg-(--c)/50 !important; margin: theme(spacing.4) theme(spacing[2.5]); }', false,
		syntax.tailwind)
	assert result.errors.map(it.message) == []string{}
	block := result.root.children[0].second
	classes := block.children[0].first.children.map(if it.kind == .identifier {
		it.name
	} else {
		'${if it.second != unsafe { nil } { it.second.name } else { '-' }} | ${it.first.name}'
	})
	assert classes == ['flex', '!mt-2', 'hover:focus | p-0.5', '- | w-[1px]!', '- | bg-(--c)/50']
	keys := block.children[1].first.children.map(it.children[0])
	assert keys.map(it.kind) == [Kind.tailwind_theme_key, .tailwind_theme_key]
	assert keys[0].children.map('${it.kind}:${it.name}${it.value}') == [
		'identifier:spacing',
		'operator:.',
		'number:4',
	]
	theme := parse_tailwind_style_sheet('@theme { --c-*: initial; }', false, syntax.tailwind)
	assert theme.errors.map(it.message) == []string{}
	assert theme.root.children[0].second.children[0].name == '--c-*'
	// A rule takes it for a selector.
	assert parse_tailwind_style_sheet('a { --c-*: 1 }', false, syntax.tailwind).errors.map(it.message) == [
		'Identifier is expected',
		'"{" is expected',
	]
	mut lexer := new_lexer(syntax)
	value := parse_tailwind_style_sheet('a { margin: theme(spacing.4) }', false, syntax.tailwind).root.children[0].second.children[0].first
	assert lexer.match_property('margin', Operand{ node: value })!.error == .no_error
	// An error of an `@apply` leaves its prelude as a raw text.
	broken := parse_tailwind_style_sheet('a { @apply !flex!; }', false, syntax.tailwind)
	assert broken.errors.map(it.message) == ['Important modifier can only appear once per utility in @apply directive']
	assert broken.root.children[0].second.children[0].first.kind == .raw
}

fn test_places() {
	source := 'a {\n  /*test*/\r\n/*test*/\r/*test*/\f/*test*/}'
	locator := new_locator(source)
	expected := {
		0:  Place{1, 1}
		1:  Place{1, 2}
		2:  Place{1, 3}
		3:  Place{1, 4}
		4:  Place{2, 1}
		5:  Place{2, 2}
		6:  Place{2, 3}
		7:  Place{2, 4}
		8:  Place{2, 5}
		9:  Place{2, 6}
		10: Place{2, 7}
		11: Place{2, 8}
		12: Place{2, 9}
		13: Place{2, 10}
		14: Place{2, 11}
		15: Place{2, 12}
		16: Place{3, 1}
		17: Place{3, 2}
		25: Place{4, 1}
		26: Place{4, 2}
		34: Place{5, 1}
		35: Place{5, 2}
		43: Place{5, 10}
	}
	for offset, place in expected {
		assert locator.place(offset) == place
		assert locator.offset_at(place.line, place.column) == offset
	}
}

// Characters of one, two, three and four bytes, past the first checkpoint of the units.
fn test_places_in_utf16_units() {
	line := 'a é € 😀 b'
	source := '${line.repeat(40)}\n${line}'
	locator := new_locator(source)
	second := locator.starts[1]
	assert locator.place(second) == Place{2, 1}
	assert locator.place(source.len - 1) == Place{2, 10}
	assert locator.offset_at(2, 10) == source.len - 1
	assert locator.place(second - 1) == Place{1, 401}
}

fn test_comments() {
	comments := parse_style_sheet('a {\n/*test*/\n}', false).comments
	assert comments == [Comment{
		value: 'test'
		start: 4
		end:   12
	}]
}

fn test_lines() {
	for source in ['a {\n/*test*/\n}', 'a {\r/*test*/\r}', 'a {\f/*test*/\f}', 'a {\r\n/*test*/\r\n}'] {
		assert lines_of(source) == ['a {', '/*test*/', '}']
	}
	assert lines_of('a {\n/*one*/\r\n/*two*/\r/*three*/\f}') == ['a {', '/*one*/', '/*two*/',
		'/*three*/', '}']
}

fn lines_of(source string) []string {
	locator := new_locator(source)
	return []string{len: locator.starts.len, init: source[locator.starts[index]..locator.line_end(index)]}
}

fn test_steps() {
	source := 'body {
	margin: 0;
	font-family: Arial, sans-serif;
}

nav a:hover {
	background-color: #555;
	padding: 10px 0;
}'
	mut depth := 0
	mut tree := []string{}
	for step in steps(parse_style_sheet(source, false).root) {
		if step.leaves {
			depth--
			continue
		}
		tree << '${depth} ${step.node.kind.type_name()}'
		depth++
		if step.node.kind != .style_sheet {
			assert step.node in step.node.parent.kids()
		}
	}
	assert depth == 0
	assert tree == ['0 StyleSheet', '1 Rule', '2 SelectorList', '3 Selector', '4 TypeSelector',
		'2 Block', '3 Declaration', '4 Value', '5 Number', '3 Declaration', '4 Value', '5 Identifier',
		'5 Operator', '5 Identifier', '1 Rule', '2 SelectorList', '3 Selector', '4 TypeSelector',
		'4 Combinator', '4 TypeSelector', '4 PseudoClassSelector', '2 Block', '3 Declaration',
		'4 Value', '5 Hash', '3 Declaration', '4 Value', '5 Dimension', '5 Number']
}

// kids are the children of a node, in the order of @eslint/css's visitor keys.
fn (n &Node) kids() []&Node {
	if n.first == unsafe { nil } && n.second == unsafe { nil } {
		return n.children
	}
	mut kids := []&Node{cap: 3}
	for child in [n.first, n.second, n.third] {
		if child != unsafe { nil } {
			kids << child
		}
	}
	return kids
}
