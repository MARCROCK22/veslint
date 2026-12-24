module rules

import estree
import time
import treesitter { node_end, node_start }

// Port of the `unicorn/no-static-only-class` rule of eslint-plugin-unicorn 79.0.0 (it has no
// options), with its fix.

const unsoc_messages = {
	'no-static-only-class': 'Use an object instead of a class with only static members.'
}

// Keywords that only mean something inside a class, so they cannot survive the move to an object
// literal.
const unsoc_class_only_keywords = ['this', 'super', 'new.target']

fn (mut c Checker) lint_unicorn_no_static_only_class(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for node in 0 .. t.nodes.len {
		if t.typ(node) !in [.class_declaration, .class_expression] {
			continue
		}
		stats.checked++
		if t.node(node, .super_class) != none
			|| (t.list(node, .decorators) or { []int{} }).len > 0 {
			continue
		}
		body := t.node(node, .body) or { continue }
		if t.typ(body) != .class_body {
			continue
		}
		members := t.list(body, .body) or { []int{} }
		if members.len == 0 || members.any(!unsoc_is_static_member(t, it)) {
			continue
		}
		// getClassHeadLocation: from the class to the token before its body.
		before_body := tokens.before(t.nodes[body].start, false) or { continue }
		mut has_fix := false
		mut fix := Fix{}
		if fixes := c.unsoc_switch_class_to_object(root, t, tokens, node) {
			has_fix, fix = c.merge_fixes(fixes)!
		}
		findings << Finding{
			stmt:       c.position_range(t.nodes[node].start, before_body.end)
			message_id: 'no-static-only-class'
			has_fix:    has_fix
			fix:        fix
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unsoc_is_static_member ports isStaticMember.
fn unsoc_is_static_member(t &estree.EsTree, node int) bool {
	// Avoid matching unexpected nodes, like a static block.
	if node < 0 || t.typ(node) !in [.property_definition, .method_definition] {
		return false
	}
	key := t.node(node, .key) or { return false }
	if !(t.flag(node, .static_) or { false }) || t.typ(key) == .private_identifier {
		return false
	}
	// TypeScript class: an `override` member needs its base class, and an object literal has no
	// `override` modifier.
	return !((t.flag(node, .declare_) or { false }) || (t.flag(node, .readonly) or { false })
		|| (t.flag(node, .override) or { false }) || t.prop(node, .accessibility) != none
		|| (t.list(node, .decorators) or { []int{} }).len > 0)
}

// unsoc_references_class_name ports referencesClassName: a reference to the class's name is in the
// range of `value`.
fn (mut c Checker) unsoc_references_class_name(root C.vt_node, t &estree.EsTree, value int, id int) bool {
	if id < 0 || value < 0 {
		return false
	}
	ts := t.ts_node(id) or { return false }
	tree := c.scope_tree(root)
	variable := tree.find_variable(tree.get_scope(ts), t.string_of(id, .name) or { return false },
		-1)
	if variable < 0 {
		return false
	}
	start, end := t.nodes[value].start, t.nodes[value].end
	for r in tree.variables[variable].references {
		identifier := tree.references[r].identifier
		if node_start(identifier) >= start && node_end(identifier) <= end {
			return true
		}
	}
	return false
}

// unsoc_distinct_static_members ports getDistinctStaticMembers: the members by name; none when a name
// is not known or is repeated. Classes evaluate computed names before field initializers, and fields
// can overwrite earlier or later methods with the same name.
fn (mut c Checker) unsoc_distinct_static_members(t &estree.EsTree, members []int) ?map[string]int {
	mut out := map[string]int{}
	for member in members {
		name := c.unc_static_property_name(t, member)?
		if name in out {
			return none
		}
		out[name] = member
	}
	return out
}

// unsoc_reads_declared_static_member ports readsDeclaredStaticMember: `Class.member`, only read.
fn (mut c Checker) unsoc_reads_declared_static_member(t &estree.EsTree, node int, static_members map[string]int) bool {
	expression := un_outermost_ts_expression(t, node)
	parent := t.nodes[expression].parent
	if !un_is_type(t, parent, .member_expression)
		|| (t.node(parent, .object) or { -1 }) != expression || unb_is_left_hand_side(t, parent) {
		return false
	}
	member := static_members[c.un_static_property_name(t, parent) or { return false }] or {
		return false
	}
	// Functions from fields or getters can observe the class receiver when called as a member.
	return (t.string_of(member, .kind) or { '' }) == 'method'
		|| !unc_is_reference_context(t, unb_outermost_chain_and_ts(t, parent))
}

// unsoc_can_replace_class_value ports canReplaceClassValue: nothing can use the class as a constructor.
fn (mut c Checker) unsoc_can_replace_class_value(root C.vt_node, t &estree.EsTree, node int, static_members map[string]int) bool {
	if c.unsoc_reads_declared_static_member(t, node, static_members) {
		return true
	}
	expression := un_outermost_ts_expression(t, node)
	parent := t.nodes[expression].parent
	is_declaration := t.typ(node) == .class_declaration
	if !is_declaration && !(un_is_type(t, parent, .variable_declarator)
		&& (t.node(parent, .init) or { -1 }) == expression
		&& un_is_type(t, t.node(parent, .id) or { -1 }, .identifier)
		&& (t.string_of(t.nodes[parent].parent, .kind) or { '' }) in ['let', 'const']) {
		return false
	}
	// Exports can be used as constructors in other files. A default export of an object literal would
	// also change the statement boundary before `(`, `[`, a backtick, `+`, `-`, or `/`.
	statement := if is_declaration { node } else { t.nodes[parent].parent }
	if t.typ(t.nodes[statement].parent) in [.export_named_declaration, .export_default_declaration] {
		return false
	}
	// An alias can be used as a constructor, so every use beyond initialization must read a declared
	// static member.
	declaration := t.ts_node(if is_declaration { node } else { parent }) or { return false }
	tree := c.scope_tree(root)
	for v in c.es_declared_variables(root, declaration) {
		for r in tree.variables[v].references {
			reference := tree.references[r]
			if reference.init {
				continue
			}
			identifier := c.es_index_of(t, reference.identifier) or { return false }
			if reference.type_ref || !c.unsoc_reads_declared_static_member(t, identifier, static_members) {
				return false
			}
		}
	}
	return true
}

// unsoc_uses_class_receiver: the node has a `super`, which would resolve against `Object.prototype`
// instead of `Function.prototype`, or a `this` that does more than read a declared static member.
fn (mut c Checker) unsoc_uses_class_receiver(t &estree.EsTree, node int, static_members map[string]int) bool {
	if t.typ(node) == .super || (t.typ(node) == .this_expression
		&& !c.unsoc_reads_declared_static_member(t, node, static_members)) {
		return true
	}
	for child in t.children(node) {
		if c.unsoc_uses_class_receiver(t, child, static_members) {
			return true
		}
	}
	return false
}

// unsoc_switch_class_to_object ports switchClassToObject: the fixes, none when the class cannot
// become an object.
fn (mut c Checker) unsoc_switch_class_to_object(root C.vt_node, t &estree.EsTree, tokens &SourceTokens, node int) ?[]Fix {
	if (t.flag(node, .declare_) or { false }) || (t.flag(node, .abstract_) or { false })
		|| t.node(node, .type_parameters) != none
		|| (t.list(node, .implements_) or { []int{} }).len > 0 {
		return none
	}
	id := t.node(node, .id) or { -1 }
	is_expression := t.typ(node) == .class_expression
	if is_expression && id >= 0 {
		return none
	}
	parent := t.nodes[node].parent
	body := t.node(node, .body)?
	members := t.list(body, .body) or { []int{} }
	static_members := c.unsoc_distinct_static_members(t, members)?
	if !c.unsoc_can_replace_class_value(root, t, node, static_members) {
		return none
	}
	for member in members {
		// A computed key is evaluated while the class is being created, where the class binding is
		// initialized, but the `const` the class becomes is still in its temporal dead zone.
		if c.unsoc_references_class_name(root, t, t.node(member, .key) or { -1 }, id) {
			return none
		}
		value := t.node(member, .value) or { -1 }
		if t.typ(member) == .method_definition {
			// An object cannot preserve the class receiver nor method overload declarations.
			if value < 0 || t.node(value, .body) == none
				|| c.unsoc_uses_class_receiver(t, value, static_members) {
				return none
			}
			continue
		}
		// This is a stupid way to check if the initializer of a `PropertyDefinition` uses `this`,
		// `super` or `new.target`, which only exist in a class context.
		value_text := if value >= 0 { c.un_text(t, value) } else { '' }
		// A static field initializer runs after the class binding is initialized, but the `const` the
		// class becomes is still in its temporal dead zone while it runs.
		if t.node(member, .type_annotation) != none
			|| unsoc_class_only_keywords.any(value_text.contains(it))
			|| c.unsoc_references_class_name(root, t, member, id) {
			return none
		}
	}
	mut fixes := []Fix{}
	class_token := un_first_token(t, tokens, node, 0)?
	if is_expression {
		// A concise arrow body is an `AssignmentExpression`, so a bare `{` there would be parsed as
		// a block body: `() => class { static a = 1 }.a` needs parentheses around the object.
		before_class := tokens.before(class_token.start, false)
		is_concise_arrow_body := if token := before_class {
			c.token_text(token) == '=>'
		} else {
			false
		}
		// There are comments after the keyword, and `{` is not on the same line.
		if c.un_unparenthesized_keyword_argument_parent(t, tokens, node) != none
			&& !un_same_line(t, t.nodes[body].start, t.nodes[parent].start)
			&& js_trim(c.src[class_token.end..t.nodes[body].start]) != '' {
			fixes << fix_replace_range(class_token.start, class_token.end, '{')
			opening_brace := un_first_token(t, tokens, body, 0)?
			fixes << fix_remove_range(opening_brace.start, opening_brace.end)
		} else {
			fixes << fix_replace_range(class_token.start, class_token.end, if is_concise_arrow_body {
				'('
			} else {
				''
			})
			// Avoid breaking `return class\n{ static a = 1 }.a;`.
			fixes << c.un_remove_spaces_after(class_token.end)
		}
		if is_concise_arrow_body {
			fixes << fix_insert_at(t.nodes[body].end, ')')
		}
	} else {
		fixes << fix_replace_range(class_token.start, class_token.end, 'const')
		fixes << fix_insert_at(t.nodes[body].start, '= ')
		fixes << fix_insert_at(t.nodes[body].end, ';')
	}
	for member in members {
		fixes << c.unsoc_switch_class_member_to_object_property(t, tokens, member)?
	}
	return fixes
}

// unsoc_switch_class_member_to_object_property ports switchClassMemberToObjectProperty.
fn (mut c Checker) unsoc_switch_class_member_to_object_property(t &estree.EsTree, tokens &SourceTokens, node int) ?[]Fix {
	mut fixes := []Fix{}
	static_token := un_first_token(t, tokens, node, 0)?
	if c.token_text(static_token) != 'static' {
		return none
	}
	fixes << fix_remove_range(static_token.start, static_token.end)
	fixes << c.un_remove_spaces_after(static_token.end)
	is_property := t.typ(node) == .property_definition
	maybe_semicolon := if is_property {
		un_last_token(t, tokens, node)
	} else {
		tokens.after(t.nodes[node].end, false)
	}
	semicolon := maybe_semicolon or { SourceToken{} }
	has_semicolon := maybe_semicolon != none && c.token_is(semicolon, ';')
	if is_property {
		key := t.node(node, .key)?
		// A non-computed `__proto__` property in an object literal sets its prototype.
		if !(t.flag(node, .computed) or { false }) && (c.un_property_name(t, node) or { '' }) == '__proto__' {
			fixes << fix_replace_range(t.nodes[key].start, t.nodes[key].end, "['__proto__']")
		}
		if t.node(node, .value) != none {
			// A computed key may have `]` after the key.
			equal := c.un_token_after_punctuator(tokens, t.nodes[key].end, '=')?
			fixes << fix_replace_range(equal.start, equal.end, ':')
		} else if has_semicolon {
			fixes << fix_insert_at(semicolon.start, ': undefined')
		} else {
			fixes << fix_insert_at(t.nodes[node].end, ': undefined')
		}
	}
	fixes << if has_semicolon {
		fix_replace_range(semicolon.start, semicolon.end, ',')
	} else {
		fix_insert_at(t.nodes[node].end, ',')
	}
	return fixes
}
