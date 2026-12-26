module rules

import estree
import jsregexp
import time

// Port of the `unicorn/prefer-scoped-selector` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its suggestion.

const updss_messages = {
	'prefer-scoped-selector/error':      'Use `:scope` in element selector queries.'
	'prefer-scoped-selector/suggestion': 'Prefix the selector with `:scope`.'
}

fn (mut c Checker) lint_unicorn_prefer_scoped_selector(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		if !un_is_method_call(t, node,
			methods:          ['querySelector', 'querySelectorAll']
			arguments_length: 1
		) {
			continue
		}
		stats.checked++
		callee := t.node(node, .callee) or { continue }
		object := t.node(callee, .object) or { continue }
		if undom_is_document_object(t, object) || updss_is_non_element_scope(t, object)
			|| unc_is_node_value_not_dom_node(t, object) {
			continue
		}
		argument := (t.list(node, .arguments) or { continue })[0]
		selector := un_static_string_value(t, argument) or { continue }
		if js_trim(selector) == '' {
			continue
		}
		branches := updss_split_selector_list(selector)
		if branches.all(!updss_has_combinator(it) || updss_has_scope(it)) {
			continue
		}
		mut suggestions := []Suggestion{}
		if branches.len == 1 {
			suggestions << Suggestion{
				message_id: 'prefer-scoped-selector/suggestion'
				fix:        fix_insert_at(t.nodes[argument].start + 1, ':scope ')
			}
		}
		findings << Finding{
			stmt:        c.es_tree_position(t, t.node(callee, .property) or { continue })
			message_id:  'prefer-scoped-selector/error'
			suggestions: suggestions
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// updss_is_non_element_scope ports isNonElementScopeQuery: `:scope` matches no document, shadow root
// or fragment.
fn updss_is_non_element_scope(t &estree.EsTree, receiver int) bool {
	object := unb_unwrap_ts(t, receiver)
	return un_is_member(t, object, properties: ['shadowRoot', 'contentDocument', 'ownerDocument'])
		|| un_is_method_call(t, object,
			methods:         ['attachShadow', 'cloneContents', 'createContextualFragment',
				'createDocumentFragment', 'createShadowRoot', 'extractContents', 'getRootNode',
				'parseFromString']
			optional_call:   false
			optional_member: false
		)
}

// updss_split_selector_list ports splitSelectorList: the branches at the top level, without strings,
// comments and escapes.
fn updss_split_selector_list(selector string) [][]rune {
	mut branches := [][]rune{}
	mut depth := 0
	mut quote := rune(0)
	mut current := []rune{}
	text := jsregexp.runes_of_string(selector)
	mut i := -1
	for {
		i++
		if i >= text.len {
			break
		}
		ch := text[i]
		if quote != 0 {
			if ch == `\\` {
				i++
			} else if ch == quote {
				quote = 0
			}
			continue
		}
		if ch == `/` && i + 1 < text.len && text[i + 1] == `*` {
			mut end := i + 2
			for end + 1 < text.len && !(text[end] == `*` && text[end + 1] == `/`) {
				end++
			}
			i = if end + 1 < text.len { end + 1 } else { text.len }
			continue
		}
		if ch in [`"`, `'`] {
			quote = ch
			continue
		}
		if ch == `\\` {
			i++
			current << `a`
			continue
		}
		if ch in [`(`, `[`, `{`] {
			depth++
		} else if ch in [`)`, `]`, `}`] {
			depth--
		} else if ch == `,` && depth == 0 {
			branches << current
			current = []rune{}
			continue
		}
		current << ch
	}
	branches << current
	return branches
}

// updss_has_combinator ports hasCombinator.
fn updss_has_combinator(branch []rune) bool {
	mut depth := 0
	mut stripped := []rune{}
	for ch in branch {
		if ch in [`(`, `[`, `{`] {
			if depth == 0 {
				stripped << `*`
			}
			depth++
		} else if ch in [`)`, `]`, `}`] {
			depth--
		} else if depth == 0 {
			stripped << ch
		}
	}
	if stripped.any(it in [`+`, `>`, `~`]) {
		return true
	}
	// /\S\s+\S/
	return js_trim(stripped.string()).runes().any(is_js_space(it))
}

// updss_has_scope ports scopePattern: `/(?<!:):scope(?![\w-])/i`.
fn updss_has_scope(branch []rune) bool {
	word := ':scope'.runes()
	for i in 0 .. branch.len - word.len + 1 {
		if i > 0 && branch[i - 1] == `:` {
			continue
		}
		mut same := true
		for k, ch in word {
			found := branch[i + k]
			lower := if found >= `A` && found <= `Z` { found + 32 } else { found }
			if lower != ch {
				same = false
				break
			}
		}
		after := i + word.len
		if same && (after == branch.len || !(branch[after] == `-` || undom_is_word(branch[after]))) {
			return true
		}
	}
	return false
}
