module rules

import estree
import json2
import time

// Port of the `regexp/no-useless-flag` rule of eslint-plugin-regexp 3.3.3 with its options (`ignore`,
// `strictTypes`) and its fix: flags that change nothing in the pattern, or that the methods the regular
// expression is used with ignore.

const regexp_no_useless_flag_messages = {
	'uselessIgnoreCaseFlag':      "The 'i' flag is unnecessary because the pattern only contains case-invariant characters."
	'uselessMultilineFlag':       "The 'm' flag is unnecessary because the pattern does not contain start (^) or end ($) assertions."
	'uselessDotAllFlag':          "The 's' flag is unnecessary because the pattern does not contain dots (.)."
	'uselessGlobalFlag':          "The 'g' flag is unnecessary because the regex does not use global search."
	'uselessGlobalFlagForTest':   "The 'g' flag is unnecessary because the regex is used only once in 'RegExp.prototype.test'."
	'uselessGlobalFlagForExec':   "The 'g' flag is unnecessary because the regex is used only once in 'RegExp.prototype.exec'."
	'uselessGlobalFlagForSplit':  "The 'g' flag is unnecessary because 'String.prototype.split' ignores the 'g' flag."
	'uselessGlobalFlagForSearch': "The 'g' flag is unnecessary because 'String.prototype.search' ignores the 'g' flag."
	'uselessStickyFlag':          "The 'y' flag is unnecessary because 'String.prototype.split' ignores the 'y' flag."
	'uselessFlagsOwned':          'The flags of this RegExp literal are useless because only the source of the regex is used.'
}

struct RxnufOptions {
	ignore       []string
	strict_types bool = true
}

fn rxnuf_options(options []json2.Any) !RxnufOptions {
	o := option_object(regexp_no_useless_flag, options, ['ignore', 'strictTypes'])!
	ignore := if 'ignore' in o.values { o.string_list('ignore')! } else { []string{} }
	for flag in ignore {
		if flag !in ['i', 'm', 's', 'g', 'y'] {
			return error('option `ignore` of `${regexp_no_useless_flag}` must have only: i, m, s, g, y')
		}
	}
	return RxnufOptions{
		ignore:       ignore
		strict_types: 'strictTypes' !in o.values || o.bool_value('strictTypes')!
	}
}

// RxnufPlace is a CodePathId: the node a code path starts at (and whether it is that of the value of
// a class field) and the innermost loop, or statement of a loop, in it (-1 for none).
struct RxnufPlace {
	path     int
	is_field bool
	loop     int
}

// RxnufRead is what is known of a reference to the regular expression.
struct RxnufRead {
mut:
	marked bool
	// Used in `exec` or `test`, and where.
	has_place bool
	place     RxnufPlace
}

// RxnufReference is a RegExpReference: a regular expression and how it is used.
@[heap]
struct RxnufReference {
	re RxRegExp
mut:
	tracked     bool = true
	reads       map[int]RxnufRead
	used        map[string][]int
	defined     RxnufPlace
	has_defined bool
}

fn (r &RxnufReference) is_used(methods []string) bool {
	return methods.any(it in r.used)
}

fn (mut c Checker) lint_regexp_no_useless_flag(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	options := rxnuf_options(c.rule_options(regexp_no_useless_flag))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	regexps := c.rx_parsed_regexps(root, abs_path)
	for re in regexps {
		stats.checked++
		if !re.owns_flags {
			continue
		}
		ast := &re.ast
		if re.flags.ignore_case && 'i' !in options.ignore {
			a := c.rx_analysis(&re)
			if !c.rx_case_analysis(a).is_case_variant(ast.root, false) {
				findings << c.rxnuf_report(t, &re, 'i', 'uselessIgnoreCaseFlag', true)
			}
		}
		if re.flags.multiline && 'm' !in options.ignore
			&& !ast.visit_events().any(ast.nodes[it.node].kind == .assertion
				&& ast.nodes[it.node].assertion_kind in [.start, .end]) {
			findings << c.rxnuf_report(t, &re, 'm', 'uselessMultilineFlag', true)
		}
		if re.flags.dot_all && 's' !in options.ignore
			&& !ast.visit_events().any(ast.nodes[it.node].kind == .character_set
				&& ast.nodes[it.node].set_kind == .any) {
			findings << c.rxnuf_report(t, &re, 's', 'uselessDotAllFlag', true)
		}
	}
	// createOwnedRegExpFlagsVisitor.
	for re in regexps {
		if re.kind != .source {
			continue
		}
		if !re.source.has_regexp_value {
			for literal in rx_owned_regexp_literals(t, re.source) {
				findings << rxnuf_owned_report(c, t, literal)
			}
		} else if (t.list(re.regexp_node, .arguments) or { []int{} }).len >= 2 && re.source.owned_node >= 0 {
			findings << rxnuf_owned_report(c, t, re.source.owned_node)
		}
	}
	if 'g' !in options.ignore && regexps.any(it.flags.global) {
		short := ['match', 'matchAll', 'replace', 'replaceAll']
		for r in c.rxnuf_references(root, t, abs_path, regexps.filter(it.flags.global), short, options.strict_types) {
			if id := rxnuf_global_verdict(r) {
				findings << c.rxnuf_report(t, &r.re, 'g', id, id != 'uselessGlobalFlag' && rxnuf_is_fixable(r))
			}
		}
	}
	if 'y' !in options.ignore && regexps.any(it.flags.sticky) {
		short := ['search', 'exec', 'test', 'match', 'matchAll', 'replace', 'replaceAll']
		for r in c.rxnuf_references(root, t, abs_path, regexps.filter(it.flags.sticky), short, options.strict_types) {
			if r.reads.values().all(it.marked) {
				findings << c.rxnuf_report(t, &r.re, 'y', 'uselessStickyFlag', 'split' in r.used
					&& rxnuf_is_fixable(r))
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// rxnuf_report is the report of a flag, with fixRemoveFlag.
fn (c &Checker) rxnuf_report(t &estree.EsTree, re &RxRegExp, flag string, id string, fixable bool) Finding {
	finding := c.rx_flag_report(t, re.regexp_node, re.flags_node, flag, id, {})
	if !fixable || re.flags_string == '' {
		return finding
	}
	return rx_with_fix(finding, c.rx_fix_replace_flags(t, re, re.flags_string.replace_once(flag, ''), true))
}

// rxnuf_owned_report ports removeFlags: only the `u` flag of the literal matters.
fn rxnuf_owned_report(c &Checker, t &estree.EsTree, literal int) []Finding {
	regex := t.prop(literal, .regex) or { return [] }
	kept := 'u'.repeat(regex.str2.count('u'))
	if kept == regex.str2 {
		return []
	}
	start, end := rx_flags_range(t, literal) or { return [] }
	return [rx_with_fix(c.rx_flags_report(t, literal, literal, 'uselessFlagsOwned', {}), fix_replace_range(start,
		end, kept))]
}

// rxnuf_is_fixable tells if the regular expression is written where it is used, its only use.
fn rxnuf_is_fixable(r &RxnufReference) bool {
	if r.used.len != 1 {
		return false
	}
	for _, nodes in r.used {
		return nodes.len == 1 && nodes[0] == r.re.regexp_node
	}
	return false
}

// rxnuf_global_verdict ports getReportData of the `g` flag: the message, or none.
fn rxnuf_global_verdict(r &RxnufReference) ?string {
	mut count := 0
	for _, read in r.reads {
		if !read.marked {
			return none
		}
		if read.has_place {
			count++
			// The flag matters when it is used more than once, or it can be.
			if !r.has_defined || r.defined != read.place || count > 1 {
				return none
			}
		}
	}
	if r.used.len == 1 {
		for method, nodes in r.used {
			if method == 'split' {
				return 'uselessGlobalFlagForSplit'
			}
			if method == 'search' {
				return 'uselessGlobalFlagForSearch'
			}
			if method == 'exec' && nodes.len == 1 {
				return 'uselessGlobalFlagForExec'
			}
			if method == 'test' && nodes.len == 1 {
				return 'uselessGlobalFlagForTest'
			}
		}
	}
	return 'uselessGlobalFlag'
}

fn rxnuf_is_loop(t &estree.EsTree, node int) bool {
	return t.typ(node) in [.while_statement, .do_while_statement, .for_statement, .for_in_statement,
		.for_of_statement]
}

// rxnuf_place is the code path that the node is in and its loop.
fn rxnuf_place(t &estree.EsTree, node int) RxnufPlace {
	mut loop := -1
	mut n := node
	for {
		parent := rx_parent(t, n)
		if loop < 0 {
			if rxnuf_is_loop(t, n) {
				loop = n
			} else if parent >= 0 && rxnuf_is_loop(t, parent) {
				name := t.typ(n).type_name()
				if name.ends_with('Statement') || name.ends_with('Declaration') {
					loop = n
				}
			}
		}
		if parent < 0 || t.typ(n) in [.function_declaration, .function_expression,
			.arrow_function_expression, .static_block] {
			return RxnufPlace{n, false, loop}
		}
		if t.typ(parent) == .property_definition && (t.node(parent, .value) or { -1 }) == n {
			return RxnufPlace{n, true, loop}
		}
		n = parent
	}
	return RxnufPlace{n, false, loop}
}

// rxnuf_references ports createRegExpReferenceExtractVisitor: the regular expressions and how they
// are used, without the ones that `short` methods use or that cannot be followed. The order of the
// file matters: what is used before the literal is not seen.
fn (mut c Checker) rxnuf_references(root C.vt_node, t &estree.EsTree, abs_path string, regexps []RxRegExp, short []string, strict_types bool) []&RxnufReference {
	mut list := []&RxnufReference{}
	mut by_node := map[int]int{}
	mut literals := map[int]RxRegExp{}
	for re in regexps {
		if re.kind == .source {
			c.rxnuf_add(root, t, re, mut list, mut by_node)
		} else {
			literals[re.regexp_node] = re
		}
	}
	for step in t.steps() {
		node := step.node
		typ := t.typ(node)
		if !step.leave {
			if typ == .literal && node in literals {
				c.rxnuf_add(root, t, literals[node], mut list, mut by_node)
			}
			continue
		}
		if typ !in [.literal, .new_expression, .call_expression] {
			continue
		}
		if k := by_node[node] {
			if list[k].re.regexp_node == node {
				mut r := list[k]
				r.defined = rxnuf_place(t, node)
				r.has_defined = true
			}
		}
		if typ != .call_expression || !rx_is_known_method_call(t, node, {
			'search':     1
			'split':      1
			'test':       1
			'exec':       1
			'match':      1
			'matchAll':   1
			'replace':    2
			'replaceAll': 2
		}) {
			continue
		}
		method := rx_method_name(t, node)
		object := t.node(t.node(node, .callee) or { continue }, .object) or { continue }
		argument := (t.list(node, .arguments) or { continue })[0]
		on_object := method in ['test', 'exec']
		used := if on_object { object } else { argument }
		k := by_node[used] or { continue }
		mut r := list[k]
		if method in ['match', 'matchAll', 'replace', 'replaceAll'] {
			r.used[method] << used
			continue
		}
		if r.is_used(short) {
			continue
		}
		if !on_object {
			is_string := if strict_types {
				c.rx_is_string(root, t, abs_path, object)
			} else {
				c.rx_maybe_string(root, t, abs_path, object)
			}
			if !is_string {
				r.tracked = false
				continue
			}
		}
		if used in r.reads {
			r.reads[used] = if on_object {
				RxnufRead{true, true, rxnuf_place(t, node)}
			} else {
				RxnufRead{
					...r.reads[used]
					marked: true
				}
			}
		}
		r.used[method] << used
	}
	return list.filter(it.reads.len > 0 && it.tracked && !it.is_used(short))
}

fn (mut c Checker) rxnuf_add(root C.vt_node, t &estree.EsTree, re RxRegExp, mut list []&RxnufReference, mut by_node map[int]int) {
	mut r := &RxnufReference{
		re: re
	}
	list << r
	by_node[re.regexp_node] = list.len - 1
	for ref in c.rx_expression_references(root, t, re.regexp_node) {
		if ref.kind in [.argument, .member] {
			by_node[ref.node] = list.len - 1
			r.reads[ref.node] = RxnufRead{}
		} else {
			r.tracked = false
		}
	}
}
