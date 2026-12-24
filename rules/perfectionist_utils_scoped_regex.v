module rules

import estree
import json2

// The scoped regular expressions of eslint-plugin-perfectionist 5.14.0 (utils/scoped-regex/):
// the patterns of useConfigurationIf (declarationMatchesPattern, declarationCommentMatchesPattern
// and callingFunctionNamePattern) that read the nodes around what is sorted, the closest one or,
// with `scope: 'deep'`, all of them.

// PfNodeValues ports NodeValuesComputer: what the patterns are matched with.
type PfNodeValues = fn (ctx &PfContext, node int) []string

// pf_matches_scoped_expressions ports matchesScopedExpressions: a shallow pattern matches the first
// of `parent_nodes`, or a deep one any of them, among those of `allowed_types`.
fn (ctx &PfContext) pf_matches_scoped_expressions(scoped_regex_option json2.Any, parent_nodes []int, allowed_types []estree.NodeType, values PfNodeValues) !bool {
	if !pf_truthy(scoped_regex_option) {
		return true
	}
	patterns := if scoped_regex_option is []json2.Any {
		scoped_regex_option.as_array()
	} else {
		[scoped_regex_option]
	}
	mut shallow := []json2.Any{}
	mut deep := []json2.Any{}
	for pattern in patterns {
		if pattern is map[string]json2.Any
			&& pf_opt_string(pattern.as_map(), 'scope') == 'deep' {
			deep << pattern
		} else {
			shallow << pattern
		}
	}
	for i, parent in parent_nodes {
		if ctx.t.typ(parent) !in allowed_types {
			continue
		}
		node_values := values(ctx, parent)
		if i == 0 && pf_any_matches(node_values, shallow)! {
			return true
		}
		if pf_any_matches(node_values, deep)! {
			return true
		}
	}
	return false
}

fn pf_any_matches(values []string, patterns []json2.Any) !bool {
	for pattern in patterns {
		for value in values {
			if pf_matches(value, pattern)! {
				return true
			}
		}
	}
	return false
}

// pf_passes_has_numeric_keys_only ports passesHasNumericKeysOnlyFilter: without
// `hasNumericKeysOnly` anything passes.
fn pf_passes_has_numeric_keys_only(condition map[string]json2.Any, has_only_numeric_keys bool) bool {
	expected := condition['hasNumericKeysOnly'] or { return true }
	return pf_truthy(expected) == has_only_numeric_keys
}

// pf_comment_values are the trimmed values of the comments before a node, which
// declarationCommentMatchesPattern is matched with.
fn (ctx &PfContext) pf_comment_values(node int) []string {
	return ctx.tokens.comments_before(ctx.t.nodes[node].start).map(js_trim(ctx.pf_comment_value(it)))
}

// pf_has_numeric_key: the key of the node is a Literal whose value is a number.
fn pf_has_numeric_key(t &estree.EsTree, node int) bool {
	key := t.node(node, .key) or { return false }
	return t.typ(key) == .literal && t.get(key, .value) is f64
}
