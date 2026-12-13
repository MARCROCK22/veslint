module rules

import estree
import json2
import jsregexp
import treesitter { node_end, node_start }

// Helpers shared by the ports of the `react-hooks/*` rules of eslint-plugin-react-hooks 7.1.1
// (prefix rh_), on the ESTree.

// rh_name is `node.name` when it is a string (an Identifier, a PrivateIdentifier, a
// JSXIdentifier), '' for none.
fn rh_name(t &estree.EsTree, node int) string {
	if node < 0 {
		return ''
	}
	return t.string_of(node, .name) or { '' }
}

// rh_child is a property of a node that is a node, -1 when the node has none (or is -1).
fn rh_child(t &estree.EsTree, node int, key estree.Key) int {
	if node < 0 {
		return -1
	}
	return t.node(node, key) or { -1 }
}

// rh_is: the node is there and has that type.
fn rh_is(t &estree.EsTree, node int, typ estree.NodeType) bool {
	return node >= 0 && t.typ(node) == typ
}

// rh_text is sourceCode.getText(node).
fn rh_text(t &estree.EsTree, node int) string {
	return t.src[t.nodes[node].start..t.nodes[node].end]
}

fn rh_range_key(start int, end int) u64 {
	return (u64(start) << 32) | u64(end)
}

// rh_node_key names an identifier by its range, as the references of the scope tree do
// (rh_reference_key).
fn rh_node_key(t &estree.EsTree, node int) u64 {
	return rh_range_key(t.nodes[node].start, t.nodes[node].end)
}

fn rh_reference_key(ref ScopeReference) u64 {
	return rh_range_key(node_start(ref.identifier), node_end(ref.identifier))
}

// rh_is_shorthand_key: the key of `{ name }`, another Identifier at the place of its value, which
// is the one with the reference.
fn rh_is_shorthand_key(t &estree.EsTree, node int) bool {
	parent := t.nodes[node].parent
	return rh_is(t, parent, .property) && (t.flag(parent, .shorthand) or { false })
		&& rh_child(t, parent, .key) == node
}

// RhRegExp is a RegExp, or undefined (not `set`).
struct RhRegExp {
	set bool
	re  jsregexp.JsRegex
}

fn (mut c Checker) rh_new_regexp(pattern string) !RhRegExp {
	return RhRegExp{
		set: true
		re:  c.cached_js_regex(pattern, '')!
	}
}

// test is `regexp && regexp.test(name)`.
fn (r &RhRegExp) test(name string) bool {
	return r.set && (r.re.test(utf16_units(name)) or { false })
}

// rh_additional_effect_hooks is getAdditionalEffectHooksFromSettings: the setting
// `react-hooks`.additionalEffectHooks, when it is a string.
fn (mut c Checker) rh_additional_effect_hooks() !RhRegExp {
	settings := c.settings['react-hooks'] or { return RhRegExp{} }
	if settings is map[string]json2.Any {
		hooks := settings['additionalEffectHooks'] or { return RhRegExp{} }
		if hooks is string {
			return c.rh_new_regexp(hooks)!
		}
	}
	return RhRegExp{}
}
