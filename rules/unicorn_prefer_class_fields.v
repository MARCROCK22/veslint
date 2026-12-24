module rules

import estree
import time

// Port of the `unicorn/prefer-class-fields` rule of eslint-plugin-unicorn 79.0.0 (it has no
// options), with its fix and suggestion.

const upcfl_messages = {
	'prefer-class-fields/error':      'Prefer class field declaration over `this` assignment in constructor for static values.'
	'prefer-class-fields/suggestion': 'Encountered same-named class field declaration and `this` assignment in constructor. Replace the class field declaration with the value from `this` assignment.'
}

// `TSAbstractPropertyDefinition` is a declaration-only field, it cannot have an initializer.
const upcfl_field_types = [estree.NodeType.accessor_property, .property_definition,
	.ts_abstract_property_definition]

fn (mut c Checker) lint_unicorn_prefer_class_fields(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for class_body in 0 .. t.nodes.len {
		if t.typ(class_body) != .class_body {
			continue
		}
		stats.checked++
		members := t.list(class_body, .body) or { continue }
		constructor := upcfl_constructor(t, members)
		if constructor < 0 {
			continue
		}
		function := t.node(constructor, .value) or { continue }
		parameters := t.list(function, .params) or { []int{} }
		mut seen := []string{}
		function_body := t.node(function, .body) or { continue }
		for node in t.list(function_body, .body) or { []int{} } {
			if t.typ(node) == .empty_statement {
				continue
			}
			left := upcfl_literal_assignment_target(t, node)
			if left < 0 {
				break
			}
			property := t.node(left, .property) or { break }
			key := c.upcfl_property_key(t, property, t.flag(left, .computed) or { false })
			// A public `__proto__` assignment may call the inherited setter.
			if key == '' || key == '.__proto__' || key in seen {
				break
			}
			// A TypeScript parameter property already declares and initializes the field.
			if c.upcfl_has_parameter_property(t, parameters, key) {
				break
			}
			mut matching := []int{}
			for member in members {
				if (t.typ(member) == .method_definition || t.typ(member) in upcfl_field_types)
					&& c.upcfl_member_key(t, member) == key {
					matching << member
				}
			}
			is_private := t.typ(property) == .private_identifier
			if is_private && matching.len == 0 {
				break
			}
			mut finding := Finding{
				stmt:       c.es_tree_position(t, node)
				message_id: 'prefer-class-fields/error'
			}
			// A `get`/`set` accessor or a method defines the property on the prototype, a data field
			// would shadow it. A private name is unique in the whole class, a `static` member with
			// that name is already the declaration.
			if matching.any((is_private && (t.flag(it, .static_) or { false }))
				|| (t.typ(it) == .method_definition && !(t.flag(it, .static_) or { false }))) {
				if seen.len == 0 {
					findings << finding
				}
				break
			}
			// Only the first assignment has a fix, so that applying one cannot move it ahead of
			// another assignment.
			if seen.len == 0 {
				finding = c.upcfl_with_fix(t, tokens, finding, UpcflAssignment{
					node:        node
					left:        left
					constructor: constructor
					class_body:  class_body
					members:     members
					parameters:  parameters
					matching:    matching
				})!
			}
			findings << finding
			seen << key
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// upcfl_constructor is the constructor with a body among the members of a class, -1 for none.
fn upcfl_constructor(t &estree.EsTree, members []int) int {
	for member in members {
		if t.typ(member) == .method_definition && (t.string_of(member, .kind) or { '' }) == 'constructor'
			&& !(t.flag(member, .computed) or { false }) && !(t.flag(member, .static_) or { false })
			&& un_is_type(t, t.node(member, .value) or { -1 }, .function_expression) {
			return member
		}
	}
	return -1
}

// upcfl_literal_assignment_target is the `this.key` of a statement `this.key = <literal value>`, -1 for
// any other statement.
fn upcfl_literal_assignment_target(t &estree.EsTree, statement int) int {
	if t.typ(statement) != .expression_statement {
		return -1
	}
	expression := t.node(statement, .expression) or { return -1 }
	if t.typ(expression) != .assignment_expression
		|| (t.string_of(expression, .operator) or { '' }) != '=' {
		return -1
	}
	left := t.node(expression, .left) or { return -1 }
	if t.typ(left) != .member_expression
		|| !un_is_type(t, t.node(left, .object) or { -1 }, .this_expression)
		|| !unc_is_literal_value(t, t.node(expression, .right) or { -1 }) {
		return -1
	}
	return left
}

// upcfl_property_key ports getPropertyKey: `.name` or `#name`, '' for an unknown key.
fn (mut c Checker) upcfl_property_key(t &estree.EsTree, node int, computed bool) string {
	if !computed && t.typ(node) == .identifier {
		return '.' + (t.string_of(node, .name) or { return '' })
	}
	if t.typ(node) == .private_identifier {
		return '#' + (t.string_of(node, .name) or { return '' })
	}
	if unc_is_literal_property_key(t, node) {
		return '.' + (c.un_string_if_constant(t, node) or { return '' })
	}
	return ''
}

fn (mut c Checker) upcfl_member_key(t &estree.EsTree, member int) string {
	key := t.node(member, .key) or { return '' }
	return c.upcfl_property_key(t, key, t.flag(member, .computed) or { false })
}

// upcfl_has_parameter_property: a parameter property of the constructor declares the key.
fn (mut c Checker) upcfl_has_parameter_property(t &estree.EsTree, parameters []int, key string) bool {
	for parameter in parameters {
		if t.typ(parameter) != .ts_parameter_property {
			continue
		}
		inner := t.node(parameter, .parameter) or { continue }
		// `private x = 1` is an `AssignmentPattern`.
		name := t.node(inner, .left) or { inner }
		if c.upcfl_property_key(t, name, false) == key {
			return true
		}
	}
	return false
}

// UpcflAssignment is the first assignment of a constructor and where it is.
struct UpcflAssignment {
	node        int // its statement
	left        int
	constructor int
	class_body  int
	members     []int
	parameters  []int
	matching    []int // the members with the same key
}

// upcfl_with_fix ports addFixOrSuggestion: the problem with a fix, or with a suggestion when the class
// has a field with that name and an initializer.
fn (mut c Checker) upcfl_with_fix(t &estree.EsTree, tokens &SourceTokens, problem Finding, a UpcflAssignment) !Finding {
	right := t.node(t.node(a.node, .expression) or { return problem }, .right) or { return problem }
	existing_fields := a.matching.filter(t.typ(it) in upcfl_field_types
		&& !(t.flag(it, .static_) or { false }))
	existing := if existing_fields.len > 0 { existing_fields[0] } else { -1 }
	// A field with `abstract`, `declare`, or a definite assignment assertion cannot have an
	// initializer. With duplicate fields, a later field could reset the value to `undefined`.
	// Decorators can transform initializers and intercept writes to auto-accessors.
	if existing_fields.len > 1 || (existing >= 0 && (upcfl_cannot_have_initializer(t, existing)
		|| (t.list(existing, .decorators) or { []int{} }).len > 0)) {
		return problem
	}
	// Moving a default can change the inferred field type or narrow its type differently within the
	// constructor, so in TypeScript only the simplest assignments are moved.
	if (t.flag(a.left, .computed) or { false })
		|| (existing >= 0 && (t.flag(existing, .computed) or { false }))
		|| t.typ(right) !in [.literal, .template_literal] {
		return problem
	}
	// Base-class fields initialize before constructor parameter defaults.
	if a.parameters.any(ucfs_is_node_contains_lexical_this(t, it)) {
		return problem
	}
	if existing >= 0 && c.upcfl_later_field_can_observe(t, a, existing) {
		return problem
	}
	if c.upcfl_has_comments_affected_by_edit(t, tokens, a, existing) {
		return problem
	}
	_, fix := c.merge_fixes(c.upcfl_fixes(t, tokens, a, existing, right) or { return problem })!
	if existing >= 0 && t.node(existing, .value) != none {
		return Finding{
			...problem
			suggestions: [
				Suggestion{
					message_id: 'prefer-class-fields/suggestion'
					fix:        fix
				},
			]
		}
	}
	return Finding{
		...problem
		has_fix: true
		fix:     fix
	}
}

// upcfl_cannot_have_initializer ports cannotHaveInitializer.
fn upcfl_cannot_have_initializer(t &estree.EsTree, property int) bool {
	return (t.flag(property, .declare_) or { false }) || (t.flag(property, .definite) or { false })
		|| t.typ(property) == .ts_abstract_property_definition
}

// upcfl_later_field_can_observe: a later field can observe the moved value in an initializer or
// decorator, or overwrite a public field through an unknown key.
fn (mut c Checker) upcfl_later_field_can_observe(t &estree.EsTree, a UpcflAssignment, existing int) bool {
	is_private := un_is_type(t, t.node(a.left, .property) or { -1 }, .private_identifier)
	for member in a.members[a.members.index(existing) + 1..] {
		if t.typ(member) !in upcfl_field_types || (t.flag(member, .static_) or { false }) {
			continue
		}
		if (t.list(member, .decorators) or { []int{} }).len > 0 {
			return true
		}
		if value := t.node(member, .value) {
			if !unc_is_literal_value(t, value) {
				return true
			}
		}
		if (t.flag(member, .computed) or { false }) && !is_private
			&& c.upcfl_member_key(t, member) == '' {
			return true
		}
	}
	return false
}

// upcfl_has_comments_affected_by_edit ports hasCommentsAffectedByEdit: moving the assignment can detach
// line-based comments, replacing an initializer can remove the comments inside it, and an edit can
// split a line directive from the line it covers.
fn (c &Checker) upcfl_has_comments_affected_by_edit(t &estree.EsTree, tokens &SourceTokens, a UpcflAssignment, existing int) bool {
	start_line, _ := t.line_column(t.nodes[a.node].start)
	end_line, _ := t.line_column(t.nodes[a.node].end)
	if tokens.comments_before(t.nodes[a.node].start).len > 0 {
		return true
	}
	for comment in tokens.comments {
		comment_start, _ := t.line_column(comment.start)
		comment_end, _ := t.line_column(comment.end)
		if comment_end >= start_line - 1 && comment_start <= end_line {
			return true
		}
	}
	mut destination_start := t.nodes[a.class_body].end - 1 // the closing brace
	mut destination_end := t.nodes[a.class_body].end
	if existing >= 0 {
		if value := t.node(existing, .value) {
			if tokens.comments_inside(t.nodes[value].start, t.nodes[value].end).len > 0 {
				return true
			}
		}
		destination_start = t.nodes[existing].start
		destination_end = t.nodes[existing].end
	}
	first_line, _ := t.line_column(destination_start)
	last_line, _ := t.line_column(destination_end)
	for directive in c.unc_disable_directives(tokens) {
		if directive.kind !in ['disable-line', 'disable-next-line'] {
			continue
		}
		directive_line, _ := t.line_column(directive.comment.start)
		mut last_affected_line, _ := t.line_column(directive.comment.end)
		if directive.kind == 'disable-next-line' {
			last_affected_line++
		}
		if directive_line <= last_line && last_affected_line >= first_line {
			return true
		}
	}
	return false
}

// upcfl_fixes is the generator `fix` of addFixOrSuggestion: the statement goes away and its value
// becomes the initializer of the field, a new one at the end of the class when it has none.
fn (c &Checker) upcfl_fixes(t &estree.EsTree, tokens &SourceTokens, a UpcflAssignment, existing int, right int) ?[]Fix {
	mut fixes := [c.unc_remove_statement(t, tokens, a.node, a.node, false)]
	indent := if existing >= 0 {
		c.un_line_indent(t.nodes[existing].start)
	} else {
		c.un_indent_string(t, a.constructor)
	}
	mut value := c.un_text(t, right)
	if !un_has_multiline_token(t, tokens, right) {
		value = un_reindent_text(value, c.un_line_indent(t.nodes[right].start), indent)
	}
	if existing >= 0 {
		end := t.nodes[existing].end
		last_token := un_last_token(t, tokens, existing)?
		has_semicolon := c.token_is(last_token, ';')
		if old_value := t.node(existing, .value) {
			fixes << fix_replace_range(t.nodes[old_value].start, t.nodes[old_value].end, value)
			// A following computed member can become part of the new initializer.
			if !has_semicolon {
				fixes << fix_insert_at(end, ';')
			}
		} else if has_semicolon {
			fixes << fix_insert_at(last_token.start, ' = ${value}')
		} else {
			fixes << fix_insert_at(end, ' = ${value};')
		}
		return fixes
	}
	last_member := a.members.last()
	if t.typ(last_member) in upcfl_field_types
		&& !c.token_is(un_last_token(t, tokens, last_member)?, ';') {
		fixes << fix_insert_at(t.nodes[last_member].end, ';')
	}
	closing_brace := t.nodes[a.class_body].end - 1
	line_start := un_line_start(c.src, closing_brace)
	is_on_own_line := js_trim(c.src[line_start..closing_brace]) == ''
	linebreak := c.unb_linebreak()
	field := '${indent}${c.un_text(t, t.node(a.left, .property)?)} = ${value};${linebreak}'
	if is_on_own_line {
		fixes << fix_insert_at(line_start, field)
	} else {
		class_indent := c.un_line_indent(t.nodes[t.nodes[a.class_body].parent].start)
		fixes << fix_insert_at(closing_brace, '${linebreak}${field}${class_indent}')
	}
	return fixes
}
