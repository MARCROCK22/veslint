module rules

import css { Node }

// The names a .css file gives and uses, which unicorn/id-match, unicorn/consistent-compound-words and
// unicorn/name-replacements look at: port of rules/shared/css-identifiers.js of eslint-plugin-unicorn
// 81.0.2.

const uncss_animation_keywords = ['none', 'default', 'inherit', 'initial', 'unset', 'revert',
	'revert-layer', 'revert-rule']
const uncss_container_keywords = ['and', 'or', 'not', 'none', 'default', 'inherit', 'initial',
	'unset', 'revert', 'revert-layer', 'revert-rule']
const uncss_named_at_rules = ['keyframes', '-webkit-keyframes', '-moz-keyframes', '-o-keyframes',
	'container', 'custom-media', 'property']

// UncssName is a name that a listener of onCssIdentifier visits.
struct UncssName {
	name string
	// Where it is in the text, in bytes.
	start int
	end   int
	// is_dashed: it is the name of a custom property (or media query), whose `--` is not of the name.
	is_dashed bool
	step      int
	selector  string
}

// uncss_name_of is `ident.decode(name)`.
fn uncss_name_of(name string) string {
	return if name.contains('\\') { css.decode_ident(name) } else { name }
}

// uncss_names are the names of the file, as the listeners of onCssIdentifier visit them.
fn (mut f CssFile) uncss_names() []UncssName {
	if f.has_names {
		return f.names
	}
	mut found := []UncssName{}
	for i, step in f.steps {
		if step.leaves {
			continue
		}
		node := step.node
		selector := '01' + node.kind.type_name()
		match node.kind {
			.class_selector, .id_selector {
				found << UncssName{uncss_name_of(node.name), node.start, node.end, false, i, selector}
			}
			.declaration {
				name := uncss_name_of(node.name)
				if name.starts_with('--') {
					found << UncssName{name, node.start, node.start + node.name.len, true, i, selector}
				}
			}
			.layer {
				for token in css.tokenize(node.name) {
					if token.typ == .ident {
						found << UncssName{uncss_name_of(node.name[token.start..token.end]), node.start +
							token.start, node.start + token.end, false, i, selector}
					}
				}
			}
			.feature {
				name := uncss_name_of(node.name)
				if node.extra != 'media' || node.first != unsafe { nil } || !name.starts_with('--') {
					continue
				}
				text := f.text(node)
				for token in css.tokenize(text) {
					if token.typ == .ident && uncss_name_of(text[token.start..token.end]) == name {
						found << UncssName{name, node.start + token.start, node.start + token.end, true, i, selector}
						break
					}
				}
			}
			.identifier, .string_ {
				if name := uncss_visited_name(node) {
					found << UncssName{
						...name
						step:     i
						selector: selector
					}
				}
			}
			.raw {
				// Custom property values are normally opaque Raw nodes, including references in var().
				text := f.text(node)
				if !text.contains('--') && !text.contains('\\') {
					continue
				}
				for token in css.tokenize(text) {
					if token.typ != .ident {
						continue
					}
					name := uncss_name_of(text[token.start..token.end])
					if name.starts_with('--') {
						found << UncssName{name, node.start + token.start, node.start + token.end, true, i, selector}
					}
				}
			}
			else {}
		}
	}
	f.names = found
	f.has_names = true
	return found
}

// uncss_visited_name is the listener of `Identifier` and `String`: the name of an at-rule, of a container or
// of an animation, or one that starts with `--`.
fn uncss_visited_name(node &Node) ?UncssName {
	is_string := node.kind == .string_
	name := if is_string { node.value } else { uncss_name_of(node.name) }
	parent := node.parent
	if parent == unsafe { nil } {
		return none
	}
	grandparent := parent.parent
	is_first := parent.children.len > 0 && parent.children[0] == node
	at_rule := if parent.kind == .atrule_prelude && is_first && css_is(grandparent, .atrule) {
		uncss_normalized_ident(grandparent.name)
	} else {
		''
	}
	is_at_rule_name := at_rule in uncss_named_at_rules
	property := if parent.kind == .value && css_is(grandparent, .declaration) {
		uncss_normalized_ident(grandparent.name)
	} else {
		''
	}
	is_container_name := !is_string && (property == 'container-name'
		|| (property == 'container' && uncss_is_shorthand_name(node, parent)))
		&& unweb_js_lower(name) !in uncss_container_keywords
	is_animation_name := property in ['animation-name', '-webkit-animation-name']
		&& (is_string || unweb_js_lower(name) !in uncss_animation_keywords)
	if !is_at_rule_name && !is_container_name && !is_animation_name
		&& (is_string || !name.starts_with('--')) {
		return none
	}
	is_reference := !is_string && is_first && parent.kind == .function
		&& uncss_normalized_ident(parent.name) == 'var'
	return UncssName{
		name:      name
		start:     node.start
		end:       node.end
		is_dashed: is_reference || at_rule in ['property', 'custom-media']
	}
}

// uncss_is_shorthand_name ports isContainerShorthandName: in the `container` shorthand, the names come
// before the `/`.
fn uncss_is_shorthand_name(node &Node, value &Node) bool {
	for child in value.children {
		if child == node {
			return true
		}
		if child.kind == .operator && child.value == '/' {
			return false
		}
	}
	return true
}
