module acorn

// What the Svelte compiler reads with acorn (its phases/1-parse/acorn.js). Each function parses from
// where new_parser put the parser, and gives the node or the SyntaxError of what acorn refuses (with
// no_pos where acorn fails without a position). `comments` has the comments of what it read.

// parse_program is parse(): a whole <script>, whose text is the input from the start on.
pub fn (mut p Parser) parse_program() !int {
	node := p.start_node()
	return p.read(fn [node] (mut p Parser) !int {
		return p.parse_top_level(node)!
	})!
}

// parse_expression_at is parse_expression_at and, with `each`, parse_each_expression_at.
pub fn (mut p Parser) parse_expression_at(each bool) !int {
	p.preserve_parens = true
	p.each = each && p.ts
	return p.read(fn (mut p Parser) !int {
		return p.parse_expression(.no, mut p.no_refs)!
	})!
}

pub fn (mut p Parser) parse_statement_at() !int {
	return p.read(fn (mut p Parser) !int {
		p.has_exports = true
		return p.parse_statement('', true)!
	})!
}

// parse_pattern_at parses a destructuring pattern, without its type annotation.
pub fn (mut p Parser) parse_pattern_at() !int {
	return p.read(fn (mut p Parser) !int {
		node := p.parse_binding_atom()!
		p.check_lval_pattern(node, bind_none, mut p.no_clashes)!
		p.check_bindings([node])!
		return node
	})!
}

// parse_type_annotation_at parses a type annotation, from its `:` on.
pub fn (mut p Parser) parse_type_annotation_at() !int {
	return p.read(fn (mut p Parser) !int {
		return p.ts_parse_type_annotation()!
	})!
}

// parse_type_parameters_at parses the type parameters of a snippet, from the `<` on.
pub fn (mut p Parser) parse_type_parameters_at() !int {
	return p.read(fn (mut p Parser) !int {
		return p.ts_parse_type_parameters(.const_)!
	})!
}

// parse_parameters_at parses the parameters of a function, from the `(` on: a node with `params`.
pub fn (mut p Parser) parse_parameters_at() !int {
	return p.read(fn (mut p Parser) !int {
		node := p.start_node()
		p.parse_function_params(node)!
		p.check_params(node, false)!
		p.check_bindings(p.list(node, .params))!
		return p.finish_node(node, 'ArrowFunctionExpression')
	})!
}

fn (mut p Parser) read(parse fn (mut p Parser) !int) !int {
	p.next_token() or { return syntax_error(err) }
	return parse(mut p) or { return syntax_error(err) }
}

fn syntax_error(err IError) IError {
	return if err is SyntaxError {
		err
	} else {
		SyntaxError{
			pos:     no_pos
			message: err.msg()
		}
	}
}

// check_bindings: acorn-typescript allows `this` and optional parameters in destructuring patterns.
fn (mut p Parser) check_bindings(patterns []int) ! {
	for pattern in patterns {
		binding := if p.type_of(pattern) == 'AssignmentPattern' {
			p.get(pattern, .left)
		} else {
			pattern
		}
		mut ids := []int{}
		p.binding_names(binding, mut ids)
		for id in ids {
			if p.name_of(id) == 'this' {
				return p.error_at(p.start_of(id), "Unexpected keyword 'this'")
			}
			if id != binding && p.flag(id, .optional) {
				return p.error_at(p.start_of(id), 'A binding element cannot be optional')
			}
		}
	}
}

// binding_names is the compiler's extract_identifiers.
pub fn (p &Parser) binding_names(pattern int, mut ids []int) {
	match p.type_of(pattern) {
		'Identifier' {
			ids << pattern
		}
		'ObjectPattern' {
			for prop in p.list(pattern, .properties) {
				key := if p.type_of(prop) == 'RestElement' { Key.argument } else { Key.value }
				p.binding_names(p.get(prop, key), mut ids)
			}
		}
		'ArrayPattern' {
			for element in p.list(pattern, .elements) {
				p.binding_names(element, mut ids)
			}
		}
		'RestElement' {
			p.binding_names(p.get(pattern, .argument), mut ids)
		}
		'AssignmentPattern' {
			p.binding_names(p.get(pattern, .left), mut ids)
		}
		else {}
	}
}
