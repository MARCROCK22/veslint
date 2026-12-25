module rules

import estree
import json2
import jsregexp
import os
import time
import treesitter
import tsparse

// Port of the `import-x/no-duplicates` rule of eslint-plugin-import-x 4.20.4, with its options and its
// fixes.

const ix_no_duplicates_messages = {
	'duplicate': "'{{module}}' imported multiple times."
	'error':     ix_resolve_error
}

struct IxNoDuplicates {
	query         bool // considerQueryString
	reexports     bool // considerReexports
	prefer_inline bool
	has_whitelist bool
	whitelist     [][]string
}

fn ix_no_duplicates_options(options []json2.Any) !IxNoDuplicates {
	o := option_object(import_x_no_duplicates, options, ['considerQueryString', 'considerReexports',
		'prefer-inline', 'whitelist'])!
	mut whitelist := [][]string{}
	if given := o.values['whitelist'] {
		if given !is []json2.Any {
			return error('option `whitelist` of `${import_x_no_duplicates}` must be a list')
		}
		for group in given.as_array() {
			if group !is []json2.Any {
				return error('option `whitelist` of `${import_x_no_duplicates}` must be a list of lists')
			}
			whitelist << group.as_array().map(it.str())
		}
	}
	return IxNoDuplicates{
		query:         o.bool_value('considerQueryString')!
		reexports:     o.bool_value('considerReexports')!
		prefer_inline: o.bool_value('prefer-inline')!
		has_whitelist: 'whitelist' in o.values
		whitelist:     whitelist
	}
}

// IxGroup are declarations of one module: imports or re-exports.
struct IxGroup {
	name string
mut:
	nodes []int
}

// IxModuleMap are the seven maps of a ModuleMap, each with its modules in the order of the file.
struct IxModuleMap {
	parent     int
	attributes string
mut:
	maps [7][]IxGroup
}

// The maps of IxModuleMap, in the order they are told.
const ix_imported = 0
const ix_namespaces = 1
const ix_default_types = 2
const ix_namespace_types = 3
const ix_named_types = 4
const ix_reexported = 5
const ix_types_reexported = 6

fn ix_without_query(name string) string {
	return name.all_before('?')
}

// are_different ports areDifferentModules: only specifiers of one group of the whitelist are known to
// be different modules, and two queries on one entry point only when both are there with the query.
fn (o &IxNoDuplicates) are_different(a string, b string) bool {
	if a == b {
		return false
	}
	for group in o.whitelist {
		if ix_without_query(a) == ix_without_query(b) {
			if a in group && b in group {
				return true
			}
		} else if (a in group || ix_without_query(a) in group)
			&& (b in group || ix_without_query(b) in group) {
			return true
		}
	}
	return false
}

// is_split ports isSplitByWhitelist.
fn (o &IxNoDuplicates) is_split(specifiers []string) bool {
	if !o.has_whitelist {
		return false
	}
	for i, a in specifiers {
		for b in specifiers[i + 1..] {
			if !o.are_different(a, b) {
				return false
			}
		}
	}
	return true
}

// rank ports getWhitelistRank: where the whitelist names the specifier first, max_int when it does not.
fn (o &IxNoDuplicates) rank(specifier string) int {
	mut rank := 0
	for group in o.whitelist {
		mut seen := []string{}
		for entry in group {
			if entry in seen {
				continue
			}
			seen << entry
			if entry == specifier || entry == ix_without_query(specifier) {
				return rank
			}
			rank++
		}
	}
	return max_int
}

// listed_first puts the declarations with the specifier the whitelist names before the others.
fn (o &IxNoDuplicates) listed_first(t &estree.EsTree, nodes []int, specifier string) []int {
	if o.rank(specifier) == max_int {
		return nodes
	}
	mut out := nodes.filter(ix_source_value(t, it) == specifier)
	out << nodes.filter(ix_source_value(t, it) != specifier)
	return out
}

// split_whitelisted ports splitWhitelisted.
fn (o &IxNoDuplicates) split_whitelisted(t &estree.EsTree, groups []IxGroup) []IxGroup {
	if !o.has_whitelist {
		return groups
	}
	mut out := []IxGroup{}
	for group in groups {
		mut specifiers := ix_distinct(group.nodes.map(ix_source_value(t, it)))
		specifiers.sort_with_compare(fn [o] (a &string, b &string) int {
			x, y := o.rank(*a), o.rank(*b)
			if x == y {
				return js_locale_compare(*a, *b)
			}
			return if x < y { -1 } else { 1 }
		})
		mut modules := [][]string{}
		for specifier in specifiers {
			mut at := -1
			for i, members in modules {
				if members.all(!o.are_different(it, specifier)) {
					at = i
					break
				}
			}
			if at >= 0 {
				modules[at] << specifier
			} else {
				modules << [specifier]
			}
		}
		if modules.len == 1 {
			out << IxGroup{group.name, o.listed_first(t, group.nodes, modules[0][0])}
			continue
		}
		for members in modules {
			out << IxGroup{members[0], o.listed_first(t, group.nodes.filter(ix_source_value(t,
				it) in members), members[0])}
		}
	}
	return out
}

fn ix_distinct(texts []string) []string {
	mut out := []string{}
	for text in texts {
		if text !in out {
			out << text
		}
	}
	return out
}

fn ix_is_declaration_file(path string) bool {
	return path.ends_with('.d.ts') || path.ends_with('.d.cts') || path.ends_with('.d.mts')
}

// ix_split_declared ports splitDeclaredModules: the specifiers a declaration file declares with
// `declare module '…'` are different modules, like `svelte` and `svelte/transition`.
fn (mut c Checker) ix_split_declared(t &estree.EsTree, o &IxNoDuplicates, groups []IxGroup) []IxGroup {
	mut out := []IxGroup{}
	for group in groups {
		file := ix_without_query(group.name)
		if group.nodes.len < 2 || !ix_is_declaration_file(file) {
			out << group
			continue
		}
		specifiers := ix_distinct(group.nodes.map(ix_source_value(t, it)))
		if ix_distinct(specifiers.map(ix_without_query(it))).len < 2 || o.is_split(specifiers) {
			out << group
			continue
		}
		declared := c.ix_declared_modules(file)
		if declared.len == 0 {
			out << group
			continue
		}
		query := group.name[file.len..]
		mut modules := []IxGroup{}
		for node in group.nodes {
			specifier := ix_without_query(ix_source_value(t, node))
			ix_add_to_group(mut modules, if specifier in declared {
				specifier + query
			} else {
				group.name
			}, node)
		}
		out << modules
	}
	return out
}

fn ix_add_to_group(mut groups []IxGroup, name string, node int) {
	for mut group in groups {
		if group.name == name {
			group.nodes << node
			return
		}
	}
	groups << IxGroup{name, [node]}
}

// ix_declared_modules ports getDeclaredModules: the names a declaration file has in its `declare module
// '…'` statements, nothing for a file that cannot be read or parsed. Each file is read once.
fn (mut c Checker) ix_declared_modules(file string) []string {
	mut store := c.ix_module_store()
	if known := store.declared[file] {
		return known
	}
	src := os.read_file(file) or { '' }
	modules := ix_parse_declared_modules(src)
	store.declared[file] = modules
	return modules
}

fn ix_parse_declared_modules(src string) []string {
	if !src.contains('module') {
		return []
	}
	parser := treesitter.new_parser() or { return [] }
	defer {
		parser.close()
	}
	parsed := tsparse.parse(parser.ts_parser(), src.trim_string_left('﻿'), 'the file') or {
		return []
	}
	defer {
		treesitter.rows_free(parsed.rows)
	}
	if parsed.rejected {
		return []
	}
	t := estree.convert_with(treesitter.root_node(parsed.rows), src.trim_string_left('﻿'),
		false, estree.Options{
			module:          true
			typescript_rows: parsed.typescript
			regexp_valid:    fn (pattern string, flags string) bool {
				return jsregexp.regexp_new(estree.utf16_units(pattern), flags) != none
			}
		}) or { return [] }
	mut out := []string{}
	for node in ix_body(&t, t.root) {
		if t.typ(node) == .ts_module_declaration {
			if name := ix_string(&t, prm_child(&t, node, .id)) {
				out << name
			}
		}
	}
	return out
}

// ix_attributes are the `with {…}` of a declaration.
fn ix_attributes(t &estree.EsTree, node int) []int {
	return t.list(node, .attributes) or { []int{} }
}

// ix_attributes_key ports getAttributesKey: only imports with equal attributes are duplicates.
fn ix_attributes_key(t &estree.EsTree, node int) string {
	mut pairs := ix_attributes(t, node).map(js_json_quote(ix_value(t, prm_child(t, it, .key))) + ':' +
		js_json_quote(ix_value(t, prm_child(t, it, .value))))
	pairs.sort()
	return pairs.join(',')
}

fn ix_specifiers(t &estree.EsTree, node int) []int {
	return t.list(node, .specifiers) or { []int{} }
}

// ix_default_name ports getDefaultImportName, '' without a default import.
fn ix_default_name(t &estree.EsTree, node int) string {
	for specifier in ix_specifiers(t, node) {
		if t.typ(specifier) == .import_default_specifier {
			return prm_name(t, prm_child(t, specifier, .local))
		}
	}
	return ''
}

fn ix_has_namespace(t &estree.EsTree, node int) bool {
	return ix_specifiers(t, node).any(t.typ(it) == .import_namespace_specifier)
}

fn ix_has_named(t &estree.EsTree, node int) bool {
	return ix_specifiers(t, node).any(t.typ(it) == .import_specifier)
}

fn ix_is_type_import(t &estree.EsTree, node int) bool {
	return t.string_of(node, .import_kind) or { '' } == 'type'
}

// ix_only_imports_types ports isTypeOnlyImport: `import type {a}` or `import {type a, type b}`.
fn ix_only_imports_types(t &estree.EsTree, node int) bool {
	specifiers := ix_specifiers(t, node)
	return ix_is_type_import(t, node)
		|| (specifiers.len > 0
			&& specifiers.all(t.typ(it) == .import_specifier && ix_is_type_import(t, it)))
}

// ix_split_side_effects ports splitSideEffectImports: `import './foo'` next to nothing but imports of
// types is what loads the module, unless `import * as ns` loads it too.
fn ix_split_side_effects(t &estree.EsTree, groups []IxGroup, loaded []int) []IxGroup {
	mut out := []IxGroup{}
	for group in groups {
		side_effects := group.nodes.filter(!ix_is_type_import(t, it)
			&& ix_specifiers(t, it).len == 0 && it !in loaded)
		rest := group.nodes.filter(it !in side_effects)
		if rest.all(ix_only_imports_types(t, it)) {
			out << IxGroup{group.name, side_effects}
			out << IxGroup{group.name, rest}
		} else {
			out << group
		}
	}
	return out
}

// ix_loaded_by_namespace ports getLoadedByNamespace: the imports of every module `import * as ns` loads.
// Both maps are split together, as the name of a module depends on the other imports of its file.
fn (mut c Checker) ix_loaded_by_namespace(t &estree.EsTree, o &IxNoDuplicates, known &IxModuleMap) []int {
	mut merged := []IxGroup{}
	for group in known.maps[ix_namespaces] {
		mut nodes := group.nodes.clone()
		for other in known.maps[ix_imported] {
			if other.name == group.name {
				nodes << other.nodes
			}
		}
		merged << IxGroup{group.name, nodes}
	}
	mut out := []int{}
	for group in o.split_whitelisted(t, c.ix_split_declared(t, o, merged)) {
		if group.nodes.any(ix_has_namespace(t, it) && !ix_is_type_only(t, it)) {
			out << group.nodes
		}
	}
	return out
}

// ix_import_map ports getImportMap.
fn ix_import_map(t &estree.EsTree, node int, prefer_inline bool) int {
	specifiers := ix_specifiers(t, node)
	if ix_is_type_import(t, node) {
		if specifiers.len > 0 && t.typ(specifiers[0]) == .import_default_specifier {
			return ix_default_types
		}
		if specifiers.len > 0 && t.typ(specifiers[0]) == .import_namespace_specifier {
			return ix_namespace_types
		}
		if !prefer_inline {
			return ix_named_types
		}
	}
	if !prefer_inline && specifiers.any(ix_is_type_import(t, it)) {
		return ix_named_types
	}
	return if ix_has_namespace(t, node) { ix_namespaces } else { ix_imported }
}

// ix_normalize_specifier ports normalizeSpecifier: `x as x` binds the same name as `x`.
fn ix_normalize_specifier(text string) string {
	trimmed := js_trim(text)
	mut words := [][]int{} // start and end of each word
	mut start := -1
	mut at := 0
	for r in trimmed.runes() {
		if is_js_space(r) {
			if start >= 0 {
				words << [start, at]
				start = -1
			}
		} else if start < 0 {
			start = at
		}
		at += r.length_in_bytes()
	}
	if start >= 0 {
		words << [start, at]
	}
	word := fn [trimmed, words] (i int) string {
		return trimmed[words[i][0]..words[i][1]]
	}
	if words.len == 3 && word(1) == 'as' && word(0) == word(2) {
		return word(0)
	}
	if words.len == 4 && word(0) == 'type' && word(2) == 'as' && word(1) == word(3) {
		return trimmed[..words[1][1]]
	}
	return trimmed
}

// ix_trim_specifier_end ports trimSpecifierEnd: a line comment keeps its line break.
fn ix_trim_specifier_end(text string) string {
	trimmed := sfcs_trim_end(text)
	return if trimmed.all_after_last('\n').contains('//') { text } else { trimmed }
}

// IxDuplicateFixer writes the fixes of one file.
struct IxDuplicateFixer {
	t       &estree.EsTree
	tokens  &SourceTokens
	src     string
	options &IxNoDuplicates
	body    []int // the statements of the Program
}

fn (f &IxDuplicateFixer) start(node int) int {
	return f.t.nodes[node].start
}

fn (f &IxDuplicateFixer) end(node int) int {
	return f.t.nodes[node].end
}

fn (f &IxDuplicateFixer) text(node int) string {
	return f.src[f.start(node)..f.end(node)]
}

fn (f &IxDuplicateFixer) is_punctuator(token SourceToken, text string) bool {
	return token.kind == .punctuator && f.src[token.start..token.end] == text
}

// brace is the first `{` or `}` of `import {…}`, none of `with {…}`.
fn (f &IxDuplicateFixer) brace(node int, text string) ?SourceToken {
	for token in f.tokens.inside(f.start(node), f.start(prm_child(f.t, node, .source)), false) {
		if f.is_punctuator(token, text) {
			return token
		}
	}
	return none
}

// split_specifiers ports splitSpecifiers: the texts between the commas of `{…}`.
fn (f &IxDuplicateFixer) split_specifiers(open SourceToken, close SourceToken) []string {
	mut out := []string{}
	mut start := open.end
	for token in f.tokens.inside(open.end, close.start, false) {
		if f.is_punctuator(token, ',') {
			out << f.src[start..token.start]
			start = token.end
		}
	}
	out << f.src[start..close.start]
	return out
}

// has_comments ports hasProblematicComments.
fn (f &IxDuplicateFixer) has_comments(node int) bool {
	start, end := f.start(node), f.end(node)
	line := ix_line(f.t, start)
	if f.tokens.comments_before(start).any(ix_line(f.t, it.end) >= line - 1) {
		return true
	}
	last_line := ix_line(f.t, end)
	if f.tokens.comments_after(end).any(ix_line(f.t, it.start) == last_line) {
		return true
	}
	open := f.brace(node, '{')
	close := f.brace(node, '}')
	for i, token in f.tokens.inside(start, end, false) {
		if i == 0 {
			continue
		}
		if left := open {
			if right := close {
				if token.start > left.start && token.start <= right.start {
					continue
				}
			}
		}
		if f.tokens.comments_before(token.start).len > 0 {
			return true
		}
	}
	return false
}

fn (f &IxDuplicateFixer) has_comments_inside(node int) bool {
	return f.tokens.comments_inside(f.start(node), f.end(node)).len > 0
}

// moves_past_imports ports movesPastOtherImports.
fn (f &IxDuplicateFixer) moves_past_imports(nodes []int) bool {
	mut start := f.start(nodes[0])
	end := start
	for node in nodes {
		if f.start(node) < start {
			start = f.start(node)
		}
	}
	return f.body.any(f.start(it) > start && f.start(it) < end && it !in nodes
		&& prm_child(f.t, it, .source) >= 0)
}

// remove takes a declaration away, with the line break after it.
fn (f &IxDuplicateFixer) remove(node int) []Fix {
	end := f.end(node)
	mut fixes := [fix_remove_range(f.start(node), end)]
	if end < f.src.len && f.src[end] == `\n` {
		fixes << fix_remove_range(end, end + 1)
	}
	return fixes
}

// IxMerged is an import with braces that goes into the first one.
struct IxMerged {
	node        int
	identifiers []string
	is_empty    bool
}

// import_fix ports getFix, with no fixes for null.
fn (f &IxDuplicateFixer) import_fix(nodes []int) []Fix {
	t := f.t
	inline := f.options.prefer_inline
	first := nodes[0]
	if !inline && nodes.any(ix_is_type_import(t, it)) && nodes.any(!ix_is_type_import(t, it)) {
		name := ix_source_value(t, first)
		if f.options.has_whitelist && nodes.any(ix_source_value(t, it) != name) {
			return []
		}
		return f.type_import_fix(nodes)
	}
	if f.options.has_whitelist && f.moves_past_imports(nodes) {
		return []
	}
	if f.has_comments(first) || ix_has_namespace(t, first)
		|| (inline && ix_has_resolution_mode(t, first)) {
		return []
	}
	default_names := ix_distinct(nodes.map(ix_default_name(t, it)).filter(it != ''))
	if default_names.len > 1 {
		return []
	}
	rest := nodes[1..].filter(!f.has_comments(it) && !ix_has_namespace(t, it))
	if ix_specifiers(t, first).len == 0 && rest.any(ix_specifiers(t, it).len > 0) {
		return []
	}
	mut merged := []IxMerged{}
	for node in rest {
		open := f.brace(node, '{') or { continue }
		close := f.brace(node, '}') or { continue }
		merged << IxMerged{
			node:        node
			identifiers: f.split_specifiers(open, close)
			is_empty:    !ix_has_named(t, node)
		}
	}
	unnecessary := rest.filter(fn [t, merged] (node int) bool {
		return !ix_has_named(t, node) && merged.all(it.node != node)
	})
	adds_default := ix_default_name(t, first) == '' && default_names.len == 1
		&& rest.any(ix_default_name(t, it) != '')
	if merged.len == 0 && unnecessary.len == 0 && !adds_default {
		return []
	}

	first_token := f.tokens.after(f.start(first), false) or { return [] }
	mut fixes := [
		// The start of the first import stays in the range of the fix, for another fix of the same pass
		// not to change what it imports.
		fix_replace_range(first_token.start, first_token.end, f.src[first_token.start..first_token.end]),
	]
	mut has_braces := false
	mut before_close := SourceToken{}
	mut existing := map[string]bool{}
	mut needs_comma := false
	if open := f.brace(first, '{') {
		if close := f.brace(first, '}') {
			has_braces = true
			before_close = f.tokens.before(close.start, false) or { open }
			if ix_has_named(t, first) {
				needs_comma = !f.is_punctuator(before_close, ',')
				for text in f.split_specifiers(open, close) {
					existing[ix_normalize_specifier(text)] = true
				}
			}
		}
	}
	mut text := ''
	for other in merged {
		is_type := ix_is_type_import(t, other.node)
		mut added := ''
		for identifier in other.identifiers {
			name := ix_normalize_specifier(identifier)
			if name == '' || name in existing {
				continue
			}
			existing[name] = true
			written := if inline && is_type {
				trimmed := sfcs_trim_start(identifier)
				identifier[..identifier.len - trimmed.len] + 'type ' + trimmed
			} else {
				identifier
			}
			added = if added != '' { '${added},${written}' } else { written }
		}
		if needs_comma && !other.is_empty && added != '' {
			text = '${ix_trim_specifier_end(text)},${added}'
		} else {
			text += added
		}
		if !other.is_empty && added != '' {
			needs_comma = true
		}
	}
	if (merged.len > 0 || adds_default) && inline && ix_is_type_import(t, first) {
		// `import type {a} from './foo'` → `import {type a} from './foo'`
		for token in f.tokens.inside(f.start(first), f.end(first), false) {
			if token.kind == .identifier && f.src[token.start..token.end] == 'type' {
				fixes << fix_remove_range(token.start, token.end + 1)
				break
			}
		}
		for specifier in ix_specifiers(t, first) {
			fixes << fix_insert_at(f.start(specifier), 'type ')
		}
	}
	default_name := if default_names.len > 0 { default_names[0] } else { '' }
	if !has_braces && merged.len > 0 && adds_default {
		fixes << fix_insert_at(first_token.end, ' ${default_name}, {${text}} from')
	} else if !has_braces && merged.len == 0 && adds_default {
		fixes << fix_insert_at(first_token.end, ' ${default_name} from')
	} else if has_braces && adds_default {
		fixes << fix_insert_at(first_token.end, ' ${default_name},')
		if merged.len > 0 {
			fixes << fix_insert_at(before_close.end, ix_trim_specifier_end(text))
		}
	} else if !has_braces && merged.len > 0 {
		specifiers := ix_specifiers(t, first)
		if specifiers.len == 0 {
			fixes << fix_insert_at(first_token.end, ' {${text}} from')
		} else {
			fixes << fix_insert_at(f.end(specifiers[0]), ', {${text}}')
		}
	} else if has_braces {
		fixes << fix_insert_at(before_close.end, ix_trim_specifier_end(text))
	}
	for other in merged {
		fixes << f.remove(other.node)
	}
	for node in unnecessary {
		fixes << f.remove(node)
	}
	return fixes
}

// reexport_fix ports getReexportsFix.
fn (f &IxDuplicateFixer) reexport_fix(nodes []int) []Fix {
	t := f.t
	first := nodes[0]
	if (f.options.has_whitelist && f.moves_past_imports(nodes)) || f.has_comments(first) {
		return []
	}
	rest := nodes[1..].filter(!f.has_comments(it) && !f.has_comments_inside(it))
	if rest.len == 0 {
		return []
	}
	mut existing := map[string]bool{}
	for specifier in ix_specifiers(t, first) {
		existing[ix_normalize_specifier(f.text(specifier))] = true
	}
	mut added := []string{}
	for node in rest {
		for specifier in ix_specifiers(t, node) {
			text := f.text(specifier)
			name := ix_normalize_specifier(text)
			if name !in existing {
				existing[name] = true
				added << text
			}
		}
	}
	close := f.brace(first, '}') or { return [] }
	before := f.tokens.before(close.start, false) or { return [] }
	mut fixes := []Fix{}
	if added.len > 0 {
		fixes << fix_insert_at(before.end, if f.is_punctuator(before, ',') {
			' ${added.join(', ')},'
		} else {
			', ${added.join(', ')}'
		})
	}
	for node in rest {
		fixes << f.remove(node)
	}
	return fixes
}

// type_import_fix ports getTypeImportFix: the types of the others go to the first `import type`.
fn (f &IxDuplicateFixer) type_import_fix(nodes []int) []Fix {
	t := f.t
	first := nodes.filter(ix_is_type_import(t, it))[0]
	rest := nodes.filter(it != first && !f.has_comments(it) && !f.has_comments_inside(it))
	if f.has_comments(first) || f.has_comments_inside(first) || rest.len == 0 {
		return []
	}
	tokens := f.tokens.inside(f.start(first), f.end(first), false)
	mut close := -1
	for i, token in tokens {
		if f.is_punctuator(token, '}') {
			close = i
			break
		}
	}
	if close < 2 {
		return []
	}
	before := tokens[close - 1]
	mut existing := map[string]bool{}
	for specifier in ix_specifiers(t, first) {
		existing[ix_normalize_specifier(f.text(specifier))] = true
	}
	mut identifiers := []string{}
	mut fixes := []Fix{}
	for node in rest {
		named := ix_specifiers(t, node).filter(t.typ(it) == .import_specifier)
		is_type := ix_is_type_import(t, node)
		mut values := []int{}
		for specifier in named {
			if !is_type && !ix_is_type_import(t, specifier) {
				values << specifier
				continue
			}
			// The blanks before the specifier stay, the inline `type` goes.
			previous := f.tokens.before(f.start(specifier), false) or { continue }
			text := f.src[previous.end..f.start(specifier)] +
				f.src[f.start(prm_child(t, specifier, .imported))..f.end(specifier)]
			name := ix_normalize_specifier(text)
			if name !in existing {
				existing[name] = true
				identifiers << text
			}
		}
		if values.len > 0 && named.len > 1 {
			// `import {type b, c} from './foo'` → `import {c} from './foo'`
			separator := f.src[f.end(named[0])..f.start(named[1])]
			fixes << fix_replace_range(f.start(named[0]), f.end(named.last()), values.map(f.text(it)).join(separator))
		} else if named.len > 0 && ix_default_name(t, node) != '' {
			// `import def, {type b} from './foo'` → `import def from './foo'`
			brace := f.brace(node, '}') or { continue }
			fixes << fix_remove_range(f.end(ix_specifiers(t, node)[0]), brace.end)
		} else {
			fixes << f.remove(node)
		}
	}
	if identifiers.len > 0 {
		// `type` of `import type` stays in the range of the fix, for another fix of the same pass not to
		// take it away.
		fixes << fix_replace_range(tokens[1].start, tokens[1].end, f.src[tokens[1].start..tokens[1].end])
		text := identifiers.join(',')
		fixes << fix_insert_at(before.end, if ix_has_named(t, first)
			&& !f.is_punctuator(before, ',') {
			',' + text
		} else {
			text
		})
	}
	return fixes
}

// ix_split_query ports the `/^([^?]*)\?(.*)$/` of considerQueryString.
fn ix_split_query(name string) ?(string, string) {
	if !name.contains('?') {
		return none
	}
	query := name.all_after_first('?')
	if query.contains_any('\r\n') || query.contains(' ') || query.contains(' ') {
		return none
	}
	return name.all_before('?'), query
}

fn (mut c Checker) lint_import_x_no_duplicates(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	options := ix_no_duplicates_options(c.rule_options(import_x_no_duplicates))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	mut modules := c.ix_modules_of(abs_path) or { return findings }
	mut types := [estree.NodeType.import_declaration]
	if options.reexports {
		types << .export_named_declaration
	}
	mut resolved := map[string]string{}
	mut maps := []IxModuleMap{}
	for node in ix_nodes(t, types) {
		stats.checked++
		mut which := 0
		if t.typ(node) == .import_declaration {
			which = ix_import_map(t, node, options.prefer_inline)
		} else {
			if prm_child(t, node, .source) < 0 || ix_specifiers(t, node).len == 0 {
				continue
			}
			which = if t.string_of(node, .export_kind) or { '' } == 'type' {
				ix_types_reexported
			} else {
				ix_reexported
			}
		}
		name := ix_source_value(t, node)
		if name !in resolved {
			mut asked, mut query := name, ''
			if options.query {
				if before, after := ix_split_query(name) {
					asked, query = before, '?${after}'
				}
			}
			found := modules.path(asked)
			resolved[name] = (if found == '' { asked } else { found }) + query
		}
		parent := c.ix_container(t, node)
		attributes := ix_attributes_key(t, node)
		mut at := -1
		for i, known in maps {
			if known.parent == parent && known.attributes == attributes {
				at = i
				break
			}
		}
		if at < 0 {
			at = maps.len
			maps << IxModuleMap{
				parent:     parent
				attributes: attributes
			}
		}
		ix_add_to_group(mut maps[at].maps[which], resolved[name], node)
	}
	for known in maps {
		for which in 0 .. 7 {
			groups := known.maps[which].filter(it.nodes.len > 1)
			if groups.len == 0 {
				continue
			}
			mut split := options.split_whitelisted(t, c.ix_split_declared(t, options, groups))
			if which == ix_imported {
				split = ix_split_side_effects(t, split, c.ix_loaded_by_namespace(t, options,
					known))
			}
			for group in split {
				if group.nodes.len < 2 {
					continue
				}
				fixer := IxDuplicateFixer{
					t:       t
					tokens:  c.un_tokens(t)
					src:     c.src
					options: &options
					body:    c.ix_program_body(t)
				}
				fixes := if which >= ix_reexported {
					fixer.reexport_fix(group.nodes)
				} else {
					fixer.import_fix(group.nodes)
				}
				for i, node in group.nodes {
					findings << c.with_fixes(c.ix_source_finding(t, prm_child(t, node, .source),
						'duplicate', {
							'module': group.name
						}), if i == 0 { fixes } else { []Fix{} })!
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return modules.finish(findings)
}
