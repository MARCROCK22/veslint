module rules

import estree
import time

// Port of the `unicorn/no-undeclared-class-members` rule of eslint-plugin-unicorn 81.0.2: `this.name` in
// a class without superclass that declares no such member.

const unucm_messages = {
	'no-undeclared-class-members':            'Class member `{{name}}` is used but not declared.'
	'no-undeclared-class-members/suggestion': 'Declare `{{name}}` as a class field.'
}

// UnucmAccess is a `this.name` of a class.
struct UnucmAccess {
	node int
	name string
}

fn (mut c Checker) lint_unicorn_no_undeclared_class_members(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut accesses := map[int][]UnucmAccess{}
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .member_expression {
			continue
		}
		stats.checked++
		name := unucm_this_member_name(t, node) or { continue }
		if name == '' {
			continue
		}
		class_body := unclasses_this_owner(t, node)
		if class_body < 0 || t.node(t.nodes[class_body].parent, .super_class) != none
			|| unclasses_is_in_static_context(t, node)
			|| unclasses_is_in_element_definition(t, node) {
			continue
		}
		accesses[class_body] << UnucmAccess{node, name}
	}
	for class_body, members in accesses {
		declared := unucm_declared_names(t, class_body)
		mut suggested := map[string]bool{}
		for access in members {
			if access.name in declared {
				continue
			}
			mut suggestions := []Suggestion{}
			if unucm_is_simple_assignment_target(t, access.node)
				&& !unucm_is_in_constructor(t, access.node) && access.name !in suggested {
				if fix := c.unucm_declaration(t, tokens, class_body, access.name) {
					suggested[access.name] = true
					suggestions << Suggestion{
						message_id: 'no-undeclared-class-members/suggestion'
						data:       {
							'name': access.name
						}
						fix:        fix
					}
				}
			}
			findings << Finding{
				stmt:        c.es_tree_position(t, access.node)
				message_id:  'no-undeclared-class-members'
				data:        {
					'name': access.name
				}
				suggestions: suggestions
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unucm_this_member_name ports getThisMemberName: `name` of `this.name`.
fn unucm_this_member_name(t &estree.EsTree, node int) ?string {
	if !un_is_type(t, node, .member_expression) || unclasses_flag(t, node, .computed)
		|| !unclasses_is_this(t, unclasses_child(t, node, .object)) {
		return none
	}
	return unclasses_property_name(t, node)
}

// unucm_is_in_constructor ports isInConstructor.
fn unucm_is_in_constructor(t &estree.EsTree, node int) bool {
	element := unclasses_element(t, node)
	return un_is_type(t, element, .method_definition)
		&& unclasses_text(t, element, .kind) == 'constructor'
}

// unucm_is_simple_assignment_target ports isSimpleAssignmentTarget.
fn unucm_is_simple_assignment_target(t &estree.EsTree, node int) bool {
	parent := t.nodes[node].parent
	return un_is_type(t, parent, .assignment_expression)
		&& unclasses_child(t, parent, .left) == node
		&& unclasses_text(t, parent, .operator) == '='
}

// unucm_parameter_property_name ports getParameterPropertyName.
fn unucm_parameter_property_name(t &estree.EsTree, node int) ?string {
	if t.typ(node) != .ts_parameter_property {
		return none
	}
	mut parameter := t.node(node, .parameter)?
	if t.typ(parameter) == .assignment_pattern {
		parameter = t.node(parameter, .left)?
	}
	return if t.typ(parameter) == .identifier { t.string_of(parameter, .name) } else { none }
}

// unucm_declared_names ports getDeclaredClassMemberNames: the instance members, the parameter
// properties and what the constructor assigns to `this`.
fn unucm_declared_names(t &estree.EsTree, class_body int) map[string]bool {
	mut declared := {
		'constructor': true
	}
	mut constructor := -1
	for member in unclasses_list(t, class_body, .body) {
		is_static := unclasses_flag(t, member, .static_)
		is_constructor := unclasses_text(t, member, .kind) == 'constructor'
		if constructor < 0 && is_constructor && !is_static && t.typ(member) == .method_definition
			&& t.node(unclasses_child(t, member, .value), .body) != none {
			constructor = member
		}
		if t.typ(member) !in [.accessor_property, .method_definition, .property_definition,
			.ts_abstract_accessor_property, .ts_abstract_method_definition,
			.ts_abstract_property_definition] || is_static || is_constructor {
			continue
		}
		name := unclasses_key_name(t, member) or { continue }
		declared[name] = true
	}
	if constructor < 0 {
		return declared
	}
	function := unclasses_child(t, constructor, .value)
	for parameter in unclasses_list(t, function, .params) {
		name := unucm_parameter_property_name(t, parameter) or { continue }
		declared[name] = true
	}
	mut stack := [unclasses_child(t, function, .body)]
	for stack.len > 0 {
		node := stack.pop()
		if t.typ(node) in [.class_declaration, .class_expression] || unb_is_function(t, node) {
			continue
		}
		if t.typ(node) == .assignment_expression && unclasses_text(t, node, .operator) == '=' {
			if name := unucm_this_member_name(t, unclasses_child(t, node, .left)) {
				declared[name] = true
			}
		}
		stack << t.children(node)
	}
	return declared
}

// unucm_declaration ports getInsertClassFieldSuggestion: the field before the first member, none when
// that member is on the line of the brace.
fn (c &Checker) unucm_declaration(t &estree.EsTree, tokens &SourceTokens, class_body int, name string) ?Fix {
	members := unclasses_list(t, class_body, .body)
	if members.len == 0 {
		return none
	}
	mut indent := c.un_indent_string(t, members[0])
	if indent == '' {
		indent = c.un_line_indent(t.nodes[t.nodes[class_body].parent].start) +
			c.un_indent_unit(t, tokens)
	}
	brace := un_first_token(t, tokens, class_body, 0)?
	comments := tokens.comments_before(t.nodes[members[0]].start)
	target := if comments.len > 0 { comments[0].start } else { t.nodes[members[0]].start }
	if t.line_of(target) == t.line_of(brace.start) {
		return none
	}
	return fix_insert_at(un_line_start(c.src, target), '${indent}${name};${c.unb_linebreak()}')
}
