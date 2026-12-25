module rules

import estree
import time
import x.json2

// Port of the `@stylistic/generator-star-spacing` rule of @stylistic/eslint-plugin 6.1.1, with its
// option (`"before"`, `"after"`, `"both"`, `"neither"`, or `before` and `after` with overrides for
// `named`, `anonymous`, `method` and `shorthand`) and its fixes.

const sgss_messages = {
	'missingBefore':    'Missing space before *.'
	'missingAfter':     'Missing space after *.'
	'unexpectedBefore': 'Unexpected space before *.'
	'unexpectedAfter':  'Unexpected space after *.'
}

struct SgssMode {
	before SgssSpace = .unwanted
	after  SgssSpace = .unwanted
}

// SgssSpace is what the options ask for on one side of the star. A comment may have it as undefined, which
// is not the same as any space there is or not: checkSpacing reports both as unwanted ones.
enum SgssSpace {
	unwanted
	wanted
	undefined
}

struct SgssOptions {
	named     SgssMode
	anonymous SgssMode
	method    SgssMode
	shorthand SgssMode
}

// sgss_definition ports optionToDefinition.
fn sgss_definition(option json2.Any, defaults SgssMode) SgssMode {
	if option is string {
		return match option {
			'before' {
				SgssMode{
					before: .wanted
				}
			}
			'after' {
				SgssMode{
					after: .wanted
				}
			}
			'both' {
				SgssMode{
					before: .wanted
					after:  .wanted
				}
			}
			'neither' {
				SgssMode{}
			}
			else {
				defaults
			}
		}
	}
	if option is map[string]json2.Any {
		return SgssMode{
			before: sgss_space(option, 'before', defaults.before)
			after:  sgss_space(option, 'after', defaults.after)
		}
	}
	return defaults
}

fn sgss_space(option map[string]json2.Any, side string, missing SgssSpace) SgssSpace {
	value := option[side] or { return missing }
	if value is bool {
		return if value { .wanted } else { .unwanted }
	}
	return .undefined
}

fn sgss_options(given []json2.Any) !SgssOptions {
	options := sty_options(given, decoded_default_options(stylistic_generator_star_spacing))
	null := json2.Any(json2.Null{})
	defaults := sgss_definition(if options.len > 0 { options[0] } else { null }, SgssMode{
		before: .wanted
	})
	object := sty_option_object(options, 0)
	method := object['method'] or { null }
	return SgssOptions{
		named:     sgss_definition(object['named'] or { null }, defaults)
		anonymous: sgss_definition(object['anonymous'] or { null }, defaults)
		method:    sgss_definition(method, defaults)
		shorthand: sgss_definition(object['shorthand'] or { method }, defaults)
	}
}

fn (mut c Checker) lint_stylistic_generator_star_spacing(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	options := sgss_options(c.rule_options(stylistic_generator_star_spacing))!
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for step in t.steps() {
		if step.leave || t.typ(step.node) !in [.function_declaration, .function_expression]
			|| !(t.flag(step.node, .generator) or { false }) {
			continue
		}
		stats.checked++
		c.sgss_check(t, tokens, step.node, options, mut findings)
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// sgss_check ports checkFunction.
fn (c &Checker) sgss_check(t &estree.EsTree, tokens &SourceTokens, node int, options SgssOptions, mut findings []Finding) {
	parent := t.nodes[node].parent
	if parent < 0 {
		return
	}
	is_shorthand := t.typ(parent) == .property && (t.flag(parent, .method) or { false })
	is_method := t.typ(parent) == .method_definition
	holder := if is_shorthand || is_method { parent } else { node }
	star := c.un_token_after_punctuator(tokens, t.nodes[holder].start, '*') or { return }
	mode := if is_shorthand {
		options.shorthand
	} else if is_method {
		options.method
	} else if t.node(node, .id) == none {
		options.anonymous
	} else {
		options.named
	}
	// The space before is only checked after a `function`, `static`… keyword.
	if !((is_shorthand || is_method) && star.start == t.nodes[parent].start) {
		if previous := tokens.before(star.start, true) {
			c.sgss_check_spacing('Before', mode.before, previous, star, mut findings)
		}
	}
	if next := tokens.after(star.end, true) {
		c.sgss_check_spacing('After', mode.after, star, next, mut findings)
	}
}

// sgss_check_spacing ports checkSpacing.
fn (c &Checker) sgss_check_spacing(side string, space SgssSpace, left SourceToken, right SourceToken, mut findings []Finding) {
	required := space == .wanted
	if space != .undefined && (right.start != left.end) == required {
		return
	}
	// `leftToken.value === '*'`, which the comment `/***/` is too.
	after := c.slay_token_value(left) == '*'
	node := if after { left } else { right }
	fix := if !required {
		fix_remove_range(left.end, right.start)
	} else if after {
		fix_insert_at(node.end, ' ')
	} else {
		fix_insert_at(node.start, ' ')
	}
	findings << c.slay_finding(node.start, node.end, if required {
		'missing${side}'
	} else {
		'unexpected${side}'
	}, fix)
}
