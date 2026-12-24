module rules

import estree
import time
import x.json2

// Port of the `@stylistic/wrap-iife` rule of @stylistic/eslint-plugin 6.1.1, with its options
// (`"outside"`, the default, `"inside"` or `"any"`, and `functionPrototypeMethods`) and its fixes.

const swif_messages = {
	'wrapInvocation': 'Wrap an immediate function invocation in parentheses.'
	'wrapExpression': 'Wrap only the function expression in parens.'
	'moveInvocation': 'Move the invocation into the parens that contain the function.'
}

struct SwifOptions {
	style             string
	prototype_methods bool
}

fn swif_options(given []json2.Any) !SwifOptions {
	options := sty_options(given, decoded_default_options(stylistic_wrap_iife))
	return SwifOptions{
		style:             sty_option_string(options, 0, 'outside')
		prototype_methods: sty_option_bool(sty_option_object(options, 1), 'functionPrototypeMethods') or {
			false
		}
	}
}

// swif_function ports getFunctionNodeFromIIFE, -1 for null.
fn swif_function(t &estree.EsTree, node int, prototype_methods bool) int {
	callee := es_tree_skip_chain(t, t.node(node, .callee) or { -1 })
	if callee < 0 {
		return -1
	}
	if t.typ(callee) == .function_expression {
		return callee
	}
	if prototype_methods && t.typ(callee) == .member_expression {
		object := t.node(callee, .object) or { -1 }
		name := es_tree_static_property_name(t, callee) or { '' }
		if object >= 0 && t.typ(object) == .function_expression && name in ['call', 'apply'] {
			return object
		}
	}
	return -1
}

// swif_is_callee_of_new ports isCalleeOfNewExpression.
fn swif_is_callee_of_new(t &estree.EsTree, node int) bool {
	mut callee := node
	mut parent := t.nodes[node].parent
	if parent >= 0 && t.typ(parent) == .chain_expression {
		callee = parent
		parent = t.nodes[parent].parent
	}
	return parent >= 0 && t.typ(parent) == .new_expression
		&& t.node(parent, .callee) or { -1 } == callee
}

fn (mut c Checker) lint_stylistic_wrap_iife(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	options := swif_options(c.rule_options(stylistic_wrap_iife))!
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for step in t.steps() {
		node := step.node
		if step.leave || t.typ(node) != .call_expression {
			continue
		}
		stats.checked++
		inner := swif_function(t, node, options.prototype_methods)
		if inner < 0 {
			continue
		}
		call := t.nodes[node]
		function := t.nodes[inner]
		call_wrapped := c.slay_is_parenthesised(t, tokens, node)
		function_wrapped := c.slay_is_parenthesised(t, tokens, inner)
		mut message_id := ''
		mut fix := Fix{}
		if !call_wrapped && !function_wrapped {
			message_id = 'wrapInvocation'
			surrounded := if options.style == 'inside' { inner } else { node }
			fix = c.swif_wrap(t, surrounded)
		} else if options.style == 'inside' && !function_wrapped {
			message_id = 'wrapExpression'
			if c.un_is_parenthesized(t, tokens, node) && !swif_is_callee_of_new(t, node) {
				// The parentheses around the call go around the function.
				paren := tokens.after(call.end, false) or { continue }
				fix = fix_replace_range(function.end, paren.end, ')' +
					c.src[function.end..paren.start])
			} else {
				// The parentheses around the call are needed.
				fix = c.swif_wrap(t, inner)
			}
		} else if options.style == 'outside' && !call_wrapped {
			message_id = 'moveInvocation'
			paren := tokens.after(function.end, false) or { continue }
			fix = fix_replace_range(paren.start, call.end, c.src[paren.end..call.end] + ')')
		}
		if message_id != '' {
			findings << c.slay_finding(call.start, call.end, message_id, fix)
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// swif_wrap is `fixer.replaceText(node, `(${sourceCode.getText(node)})`)`.
fn (c &Checker) swif_wrap(t &estree.EsTree, node int) Fix {
	start := t.nodes[node].start
	end := t.nodes[node].end
	return fix_replace_range(start, end, '(' + c.src[start..end] + ')')
}
