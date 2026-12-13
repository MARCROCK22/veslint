module rules

import estree
import refa
import regexp_ast
import regexpp

// The shared code of the `regexp/*` rules that read what a pattern matches: the analysis of a
// pattern (regexp-ast-analysis and refa, in regexp_ast/ and refa/), built when a rule first asks
// for it and kept with the regular expressions of the file, getJSRegexppAst, getParser and
// toCharSetSource of utils/refa.ts and the helpers of utils/regexp-ast/common.ts.

// rx_parsed_regexps are the regular expressions whose pattern parses: the ones createVisitor of a
// rule gets.
fn (mut c Checker) rx_parsed_regexps(root C.vt_node, abs_path string) []RxRegExp {
	return c.rx_regexps(root, abs_path).filter(it.kind in [.literal, .source])
}

// rx_tables are the character tables of refa, shared by the files a Checker lints.
fn (mut c Checker) rx_tables() &refa.Tables {
	if isnil(c.rx_refa_tables) {
		c.rx_refa_tables = refa.new_tables()
	}
	return c.rx_refa_tables
}

// refa_flags are the flags of the regular expression for the libraries.
fn (f RxFlags) refa_flags() refa.Flags {
	return refa.Flags{
		dot_all:      f.dot_all
		global:       f.global
		has_indices:  f.has_indices
		ignore_case:  f.ignore_case
		multiline:    f.multiline
		sticky:       f.sticky
		unicode:      f.unicode
		unicode_sets: f.unicode_sets
	}
}

// rx_analysis is the analysis of the pattern. Each call gives one with its own caches of the first
// characters (they depend on the order of the questions), and the sets of characters shared.
fn (mut c Checker) rx_analysis(re &RxRegExp) &regexp_ast.Analysis {
	mut a := c.rx_file.analyses[re.index] or { unsafe { &regexp_ast.Analysis(nil) } }
	if isnil(a) {
		mut tables := c.rx_tables()
		ast := unsafe { &c.rx_file.regexps[re.index].ast }
		a = regexp_ast.new_analysis(ast, re.flags.refa_flags(), mut tables)
		c.rx_file.analyses[re.index] = a
	}
	return a.fresh()
}

// rx_analysis_of_changed is the analysis of a copy of the pattern where `change` edits a node (the
// rules do it with `{ ...node, negate: false }`), with the given flags.
fn (mut c Checker) rx_analysis_of_changed(ast &regexpp.Ast, flags refa.Flags, node int, change fn (mut n regexpp.Node)) &regexp_ast.Analysis {
	mut nodes := ast.nodes.clone()
	change(mut nodes[node])
	copy := &regexpp.Ast{
		source: ast.source
		nodes:  nodes
		root:   ast.root
	}
	mut tables := c.rx_tables()
	return regexp_ast.new_analysis(copy, flags, mut tables)
}

// rx_set_is tells whether the set has those characters and no strings (`unicodeSet.equals(charSet)`).
fn rx_set_is(set &refa.UnicodeSet, chars &refa.CharSet) bool {
	return set.accept.is_empty() && set.chars.equals(chars)
}

// rx_set_source ports toCharSetSource of a set of characters; none when refa throws.
fn (mut c Checker) rx_set_source(set &refa.CharSet, flags RxFlags) ?string {
	mut tables := c.rx_tables()
	return refa.set_to_source(set, flags.refa_flags(), mut tables) or { return none }
}

// rx_first_consumed_char_plus_after ports getFirstConsumedCharPlusAfter.
fn rx_first_consumed_char_plus_after(mut a regexp_ast.Analysis, element int, direction regexp_ast.Direction) regexp_ast.FirstConsumedChar {
	consumed := a.first_consumed_char(element, direction)
	if !consumed.empty {
		return consumed
	}
	return a.concat_consumed(consumed, a.first_consumed_char_after(element, direction))
}

// rx_fix_merged is the fix of a list of fixes, none when one of them is none.
fn (c &Checker) rx_fix_merged(fixes []?Fix) ?Fix {
	mut all := []Fix{}
	for fix in fixes {
		all << fix?
	}
	ok, merged := c.merge_fixes(all) or { return none }
	if !ok {
		return none
	}
	return merged
}

// rx_fix_remove_range is `patternSource.getReplaceRange(range)?.remove(fixer)`.
fn (c &Checker) rx_fix_remove_range(t &estree.EsTree, re &RxRegExp, range RxRange) ?Fix {
	return c.rx_fix_replace_node(t, re, range, '')
}

// rx_attack is the text of an attack string: the characters, repeated. scslre writes them without the
// flags of the pattern: refa takes the `i` flag when it is shorter with it.
fn (mut c Checker) rx_attack(set &refa.CharSet, flags RxFlags) string {
	mut tables := c.rx_tables()
	source := refa.to_source_without_flags(refa.new_character_class(set), mut tables) or { '' }
	return '/${source}+/${if flags.ignore_case { 'i' } else { '' }}'
}

// rx_js_number is a number of a quantifier as JavaScript writes it.
fn rx_js_number(x f64) string {
	return js_number_to_string(x)
}
