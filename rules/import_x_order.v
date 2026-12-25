module rules

import estree
import globs
import jsregexp
import json2
import math
import time

// Port of the `import-x/order` rule of eslint-plugin-import-x 4.20.4, with its options and its fixes.

const ix_order_messages = {
	'error':                             '{{error}}'
	'noLineWithinGroup':                 'There should be no empty line within import group'
	'noLineBetweenGroups':               'There should be no empty line between import groups'
	'oneLineBetweenGroups':              'There should be at least one empty line between import groups'
	'order':                             '{{secondImport}} should occur {{order}} {{firstImport}}'
	'oneLineBetweenTheMultiLineImport':  'There should be at least one empty line between this import and the multi-line import that follows it'
	'oneLineBetweenThisMultiLineImport': 'There should be at least one empty line between this multi-line import and the import that follows it'
	'noLineBetweenSingleLineImport':     'There should be no empty lines between this single-line import and the single-line import that follows it'
}

const ix_order_types = ['builtin', 'external', 'internal', 'unknown', 'parent', 'sibling', 'index',
	'object', 'type']

struct IxPathGroup {
	pattern string
	options globs.MinimatchOptions
	group   string
	after   bool
	before  bool
mut:
	position f64
}

struct IxOrder {
mut:
	newlines         string = 'ignore' // newlines-between
	type_newlines    string = 'ignore' // newlines-between-types
	named_imports    bool
	named_exports    bool
	named_requires   bool
	named_cjs        bool
	named_groups     []string // the kinds of named.types that go before the others
	alphabetize      string = 'ignore'
	kind_order       string = 'ignore' // orderImportKind
	case_insensitive bool
	distinct_group   bool = true
	islands          bool // consolidateIslands: inside-groups
	force_fix        bool
	sort_types       bool
	unassigned       bool // warnOnUnassignedImports
	unassigned_top   bool
	excluded         []string = ['builtin', 'external', 'object']
	groups           json2.Any
	path_groups      []IxPathGroup
	max_position     f64 = 10
}

fn ix_order_options(options []json2.Any) !IxOrder {
	o := option_object(import_x_order, options, ['groups', 'pathGroupsExcludedImportTypes',
		'distinctGroup', 'pathGroups', 'newlines-between', 'newlines-between-types',
		'consolidateIslands', 'sortTypesGroup', 'forceFix', 'named', 'alphabetize',
		'warnOnUnassignedImports'])!
	mut out := IxOrder{
		sort_types: o.bool_value('sortTypesGroup')!
		force_fix:  o.bool_value('forceFix')!
	}
	lines := ['ignore', 'always', 'always-and-inside-groups', 'never']
	newlines := o.string_value('newlines-between', lines)!
	out.newlines = if newlines == '' { 'ignore' } else { newlines }
	type_newlines := o.string_value('newlines-between-types', lines)!
	out.type_newlines = if type_newlines == '' { out.newlines } else { type_newlines }
	out.islands = o.string_value('consolidateIslands', ['inside-groups', 'never'])! == 'inside-groups'
		&& 'always-and-inside-groups' in [out.newlines, out.type_newlines]
	if 'distinctGroup' in o.values {
		out.distinct_group = o.bool_value('distinctGroup')!
	}
	if given := o.values['pathGroupsExcludedImportTypes'] {
		out.excluded = given.as_array().map(it.str())
	}
	out.groups = o.values['groups'] or {
		json2.Any(['builtin', 'external', 'parent', 'sibling', 'index'].map(json2.Any(it)))
	}
	if given := o.values['warnOnUnassignedImports'] {
		out.unassigned_top = given is string && given == 'top'
		out.unassigned = out.unassigned_top || (given is bool && given)
	}
	if given := o.values['alphabetize'] {
		values := given.as_map()
		out.alphabetize = (values['order'] or { json2.Any('ignore') }).str()
		out.kind_order = (values['orderImportKind'] or { json2.Any('ignore') }).str()
		out.case_insensitive = (values['caseInsensitive'] or { json2.Any(false) }).bool()
	}
	named := o.values['named'] or { json2.Any(false) }
	if named is map[string]json2.Any {
		enabled := (named['enabled'] or { json2.Any(false) }).bool()
		out.named_imports = (named['import'] or { json2.Any(enabled) }).bool()
		out.named_exports = (named['export'] or { json2.Any(enabled) }).bool()
		out.named_requires = (named['require'] or { json2.Any(enabled) }).bool()
		out.named_cjs = (named['cjsExports'] or { json2.Any(enabled) }).bool()
		out.named_groups = match (named['types'] or { json2.Any('mixed') }).str() {
			'types-first' { ['type'] }
			'types-last' { ['value'] }
			else { []string{} }
		}
	} else if named.bool() {
		out.named_imports = true
		out.named_exports = true
		out.named_requires = true
		out.named_cjs = true
	}
	if given := o.values['pathGroups'] {
		for item in given.as_array() {
			values := item.as_map()
			position := (values['position'] or { json2.Any('') }).str()
			out.path_groups << IxPathGroup{
				pattern: (values['pattern'] or { json2.Any('') }).str()
				options: if options_ := values['patternOptions'] {
					ix_minimatch_options(options_)
				} else {
					globs.MinimatchOptions{
						nocomment: true
					}
				}
				group:   (values['group'] or { json2.Any('') }).str()
				after:   position == 'after'
				before:  position == 'before'
			}
		}
		out.place_path_groups()
	}
	return out
}

// place_path_groups ports convertPathGroupsForRanks.
fn (mut o IxOrder) place_path_groups() {
	mut after := map[string]int{}
	mut before := map[string]int{}
	mut most := 1
	for mut group in o.path_groups {
		if group.after {
			after[group.group]++
			group.position = after[group.group]
			most = math.max(most, after[group.group])
		} else if group.before {
			before[group.group]++
			most = math.max(most, before[group.group])
		}
	}
	for mut group in o.path_groups {
		if group.before {
			group.position = -before[group.group]
			before[group.group]--
		}
	}
	for o.max_position < most {
		o.max_position *= 10
	}
}

// IxRanks is what convertGroupsToRanks gives.
struct IxRanks {
	groups        map[string]f64
	types_in_list bool
}

fn ix_order_ranks(groups json2.Any) !IxRanks {
	mut ranks := map[string]f64{}
	list := groups.as_array()
	for index, group in list {
		for item in if group is []json2.Any { group } else { [group] } {
			name := if item is string { item } else { '' }
			if name !in ix_order_types {
				return error('Incorrect configuration of the rule: Unknown type `${js_json_stringify(item)}`')
			}
			if name in ranks {
				return error('Incorrect configuration of the rule: `${name}` is duplicated')
			}
			ranks[name] = index * 2
		}
	}
	types_in_list := 'type' in ranks
	for name in ix_order_types {
		if name !in ranks {
			ranks[name] = list.len * 2
		}
	}
	return IxRanks{ranks, types_in_list}
}

enum IxEntryKind {
	import_
	object // import a = b.c
	require
	export
}

// IxEntry is an ImportEntryWithRank.
struct IxEntry {
	node  int
	kind  IxEntryKind
	alias string
mut:
	value        string
	display      string
	rank         f64
	is_multiline bool
}

enum IxOrderCategory {
	named
	import_
	exports
}

// IxBlock are the imports or the exports of a block.
struct IxBlock {
	node int
mut:
	entries []IxEntry
}

fn ix_block(mut blocks []IxBlock, node int) int {
	for i, block in blocks {
		if block.node == node {
			return i
		}
	}
	blocks << IxBlock{
		node: node
	}
	return blocks.len - 1
}

// IxMovedRange is what findMovedImportRange gives.
struct IxMovedRange {
	start   int
	end     int
	code    string
	removal string
}

struct IxOrderEdit {
	start int
	end   int
	code  string
}

// IxInsertion are the imports that go to one place.
struct IxInsertion {
	at int
mut:
	entries []IxEntry
}

// IxMove is an import out of its place and the one it goes before or after, by their indexes.
struct IxMove {
	target int
	entry  int
}

// IxOrderLint is the state of the rule for a file.
struct IxOrderLint {
	t       &estree.EsTree
	tokens  &SourceTokens
	src     string
	options &IxOrder
	leading IxLeading
mut:
	checker  &Checker
	findings []Finding
}

// IxLeading are the regular expressions of getLeadingComments, for a text in lower case: the two that
// have the flag `i` are slow to compile with it.
struct IxLeading {
	pragma    jsregexp.JsRegex
	directive jsregexp.JsRegex
	reference jsregexp.JsRegex
}

fn (mut c Checker) ix_leading() !IxLeading {
	return IxLeading{
		pragma:    c.cached_js_regex(r'^[/*\s]*@ts-(?:no)?check([\s:]|$)', '')!
		directive: c.cached_js_regex(r'^[ \t/*]*(?:@ts-(?:expect-error|ignore)(?!\w)|(?:(?:eslint|oxlint)-disable-next-line|biome-ignore|prettier-ignore|type-coverage:ignore-next-line)(?![\w-]))',
			'')!
		reference: c.cached_js_regex(r'^\s*\/\s*<(reference|amd-module|amd-dependency)',
			'')!
	}
}

fn ix_is_plain_comment(token SourceToken) bool {
	return token.kind in [.line_comment, .block_comment]
}

fn (l &IxOrderLint) value_of(comment SourceToken) string {
	return es_comment_value(l.src[comment.start..comment.end])
}

fn (l &IxOrderLint) start(node int) int {
	return l.t.nodes[node].start
}

fn (l &IxOrderLint) end(node int) int {
	return l.t.nodes[node].end
}

fn (l &IxOrderLint) line(offset int) int {
	return ix_line(l.t, offset)
}

// slice is `text.slice(start, end)`.
fn (l &IxOrderLint) slice(start int, end int) string {
	return if start < end { l.src[start..end] } else { '' }
}

// leading_start ports getLeadingComments: where the comments on the lines right above what starts at
// `start` begin, or `start`.
fn (l &IxOrderLint) leading_start(start int) int {
	mut comments := []SourceToken{}
	mut below := start
	for {
		comment := l.tokens.before(below, true) or { break }
		if !ix_is_plain_comment(comment) || l.line(comment.end) != l.line(below) - 1 {
			break
		}
		if l.script_start(comment.start) >= 0
			&& l.line(l.script_start(comment.start)) == l.line(comment.start) {
			break
		}
		if before := l.tokens.before(comment.start, true) {
			if l.line(before.end) == l.line(comment.start) {
				break
			}
		}
		text := l.value_of(comment)
		value := utf16_units(text.to_lower_ascii())
		if l.leading.pragma.test(value) or { false } {
			break
		}
		if comment.kind == .line_comment && l.leading.reference.test(utf16_units(text)) or { false } {
			break
		}
		comments.prepend(comment)
		below = comment.start
	}
	if comments.len == 0 {
		return start
	}
	// The comments at the start of the file are its header, up to a directive for the next line.
	// In a .svelte file the tag of the script is before them.
	if l.checker.is_svelte() {
		return comments[0].start
	}
	if _ := l.tokens.before(comments[0].start, false) {
		return comments[0].start
	}
	for comment in comments {
		if l.leading.directive.test(utf16_units(l.value_of(comment).to_lower_ascii())) or { false } {
			return comment.start
		}
	}
	return start
}

// script_start is the end of the <script> tag when nothing of the script is before `offset`, or -1.
fn (l &IxOrderLint) script_start(offset int) int {
	if !l.checker.is_svelte() {
		return -1
	}
	start, _ := l.checker.ix_script_range(offset) or { return -1 }
	before := l.tokens.before(offset, true) or { return start }
	return if before.start < start { start } else { -1 }
}

// is_same_line ports commentOnSameLineAs.
fn (l &IxOrderLint) is_same_line(token SourceToken, line int) bool {
	return ix_is_plain_comment(token) && l.line(token.start) == line && l.line(token.end) == line
}

// end_of_comments is the end of the last comment on the line where the node ends, or of the node.
fn (l &IxOrderLint) end_of_comments(node int) int {
	line := l.line(l.end(node))
	mut end := l.end(node)
	for _ in 0 .. 100 {
		token := l.tokens.after(end, true) or { break }
		if !l.is_same_line(token, line) {
			break
		}
		end = token.end
	}
	return end
}

// line_end ports findEndOfLineWithComments.
fn (l &IxOrderLint) line_end(node int) int {
	mut at := l.end_of_comments(node)
	for at < l.src.len {
		ch := l.src[at]
		if ch == `\n` {
			return at + 1
		}
		if ch !in [` `, `\t`, `\r`] {
			break
		}
		at++
	}
	return at
}

// line_start ports findStartOfLineWithComments.
fn (l &IxOrderLint) line_start(node int) int {
	line := l.line(l.end(node))
	mut first := l.start(node)
	for _ in 0 .. 100 {
		token := l.tokens.before(first, true) or { break }
		if !l.is_same_line(token, line) {
			break
		}
		first = token.start
	}
	mut at := l.leading_start(first)
	for at > 0 && l.src[at - 1] in [` `, `\t`] {
		at--
	}
	return at
}

// The line breaks of these three are the `\n` of the text, as in the rule's own functions.

fn (l &IxOrderLint) start_of_line(index int) int {
	if index == 0 {
		return if l.src.len > 0 && l.src[0] == `\n` { 1 } else { 0 }
	}
	mut at := index
	for at > 0 && l.src[at - 1] != `\n` {
		at--
	}
	return at
}

// is_first_on_line ports onlyIndentationBefore.
fn (l &IxOrderLint) is_first_on_line(index int) bool {
	for i in l.start_of_line(index) .. index {
		if l.src[i] !in [` `, `\t`] {
			return false
		}
	}
	return true
}

// indentation ports lineIndentation.
fn (l &IxOrderLint) indentation(index int) string {
	start := l.start_of_line(index)
	mut end := start
	for end < l.src.len && l.src[end] in [` `, `\t`] {
		end++
	}
	return l.src[start..end]
}

// insertion_start ports findInsertionStart.
fn (l &IxOrderLint) insertion_start(root int) int {
	start := l.line_start(root)
	if l.is_first_on_line(start) {
		return start
	}
	mut at := start
	for at < l.start(root) && l.src[at] in [` `, `\t`] {
		at++
	}
	return at
}

// moved_range ports findMovedImportRange.
fn (l &IxOrderLint) moved_range(root int) IxMovedRange {
	start := l.line_start(root)
	end := l.line_end(root)
	code := l.slice(start, end)
	if l.is_first_on_line(start) {
		if code.ends_with('\n') {
			return IxMovedRange{start, end, code, ''}
		}
		return IxMovedRange{start, end, sfcs_trim_end(code), if end < l.src.len {
			l.indentation(start)
		} else {
			''
		}}
	}
	line_break := if code.ends_with('\r\n') {
		'\r\n'
	} else if code.ends_with('\n') {
		'\n'
	} else {
		''
	}
	last := end - line_break.len
	return IxMovedRange{start, last, l.indentation(start) + js_trim(l.slice(start, last)) +
		line_break, ''}
}

fn ix_has_body(t &estree.EsTree, node int) bool {
	if _ := t.list(node, .body) {
		return true
	}
	return prm_child(t, node, .body) >= 0
}

// root_of ports findRootNode: the statement the node is in.
fn (l &IxOrderLint) root_of(node int) int {
	mut at := node
	for {
		parent := l.t.nodes[at].parent
		if parent < 0 || ix_has_body(l.t, parent) {
			return at
		}
		at = parent
	}
	return at
}

// ix_is_require_call ports isRequireExpression.
fn ix_is_require_call(t &estree.EsTree, node int) bool {
	if node < 0 || t.typ(node) != .call_expression {
		return false
	}
	callee := prm_child(t, node, .callee)
	if callee < 0 || (t.string_of(callee, .name) or { '' }) != 'require' {
		return false
	}
	args := t.list(node, .arguments) or { return false }
	return args.len == 1 && t.typ(args[0]) == .literal
}

// can_cross ports canCrossNodeWhileReorder.
fn (l &IxOrderLint) can_cross(node int) bool {
	t := l.t
	match t.typ(node) {
		.import_declaration {
			return ix_specifiers(t, node).len > 0
		}
		.ts_import_equals_declaration {
			return prm_child(t, prm_child(t, node, .module_reference), .expression) >= 0
		}
		.variable_declaration {
			declarations := t.list(node, .declarations) or { return false }
			if declarations.len != 1 {
				return false
			}
			id := prm_child(t, declarations[0], .id)
			if id < 0 || t.typ(id) !in [.identifier, .object_pattern] {
				return false
			}
			init := prm_child(t, declarations[0], .init)
			if ix_is_require_call(t, init) {
				return true
			}
			if init < 0 || t.typ(init) != .call_expression {
				return false
			}
			callee := prm_child(t, init, .callee)
			return callee >= 0 && t.typ(callee) == .member_expression
				&& ix_is_require_call(t, prm_child(t, callee, .object))
		}
		else {
			return false
		}
	}
}

// ix_continues: a token that starts with it goes on with the statement before it.
fn ix_continues(first u8) bool {
	return first in [`(`, `+`, `-`, `/`, `<`, `[`, 0x60]
}

// joins_statements ports joinsStatementsWhenRemoved.
fn (l &IxOrderLint) joins_statements(node int) bool {
	body := l.checker.ix_siblings(l.t, node)
	mut first := body.index(node)
	mut last := first
	for first > 0 && l.t.typ(body[first - 1]) == .import_declaration {
		first--
	}
	for last + 1 < body.len && l.t.typ(body[last + 1]) == .import_declaration {
		last++
	}
	if l.checker.is_svelte() {
		// The tags of the script are tokens too.
		if start, end := l.checker.ix_script_range(l.start(node)) {
			before := l.tokens.before(l.start(body[first]), false) or { SourceToken{} }
			after := l.tokens.after(l.end(body[last]), false) or { SourceToken{} }
			return (before.end <= start || l.slice(before.start, before.end) != ';')
				&& (after.start == 0 || after.start >= end || ix_continues(l.src[after.start]))
		}
	}
	before := l.tokens.before(l.start(body[first]), false) or { return false }
	after := l.tokens.after(l.end(body[last]), false) or { return false }
	return l.slice(before.start, before.end) != ';'
		&& ix_continues(l.src[after.start])
}

// is_export_statement ports isCJSExportStatement: unlike an import, `exports.a = a` runs where it is, so
// it only moves past other exports.
fn (mut l IxOrderLint) is_export_statement(node int) bool {
	t := l.t
	if t.typ(node) != .expression_statement {
		return false
	}
	expression := prm_child(t, node, .expression)
	return t.typ(expression) == .assignment_expression
		&& l.cjs_export_name(prm_child(t, expression, .left)) != ''
}

// can_reorder ports canReorderItems.
fn (mut l IxOrderLint) can_reorder(first int, second int, force_fix bool, is_exports bool) bool {
	t := l.t
	if force_fix && t.typ(first) == .import_declaration && t.typ(second) == .import_declaration
		&& !l.joins_statements(second) {
		return true
	}
	body := l.checker.ix_siblings(t, first)
	mut from, mut to := body.index(first), body.index(second)
	if from > to {
		from, to = to, from
	}
	if from < 0 {
		return false
	}
	for node in body[from..to + 1] {
		moves_past := if is_exports { l.is_export_statement(node) } else { l.can_cross(node) }
		if !moves_past {
			return false
		}
	}
	return true
}

// description ports makeImportDescription.
fn (l &IxOrderLint) description(entry &IxEntry) string {
	if entry.kind == .export {
		return if l.t.string_of(entry.node, .export_kind) or { '' } == 'type' {
			'type export'
		} else {
			'export'
		}
	}
	return if ix_is_type_import(l.t, entry.node) { 'type import' } else { 'import' }
}

fn (l &IxOrderLint) is_same(first &IxEntry, second &IxEntry) bool {
	return first.display == second.display && l.description(first) == l.description(second)
}

// may_disable ports mayDisableRule: a comment of the file can disable the rule.
fn (l &IxOrderLint) may_disable() bool {
	for comment in l.tokens.comments {
		value := ix_before_description(l.value_of(comment))
		if !value.starts_with('eslint-disable') {
			continue
		}
		mut rest := value['eslint-disable'.len..]
		if rest.starts_with('-next-line') {
			rest = rest['-next-line'.len..]
		} else if rest.starts_with('-line') {
			rest = rest['-line'.len..]
		}
		if rest == '' {
			return true
		}
		rule_text := sfcs_trim_start(rest)
		if rule_text.len < rest.len && rule_text.contains(import_x_order) {
			return true
		}
	}
	return false
}

// ix_before_description is `value.split(/\s-{2,}\s/u, 1)[0].trim()`: a directive without its reason.
fn ix_before_description(value string) string {
	runes := value.runes()
	for i := 0; i < runes.len; i++ {
		if !is_js_space(runes[i]) {
			continue
		}
		mut end := i + 1
		for end < runes.len && runes[end] == `-` {
			end++
		}
		if end - i > 2 && end < runes.len && is_js_space(runes[end]) {
			return js_trim(runes[..i].string())
		}
	}
	return js_trim(value)
}

// move_all_fix ports makeMoveAllFix: one fix that moves all the imports of a block.
fn (mut l IxOrderLint) move_all_fix(entries []IxEntry, moves []IxMove, before bool, is_exports bool, force_fix bool) []Fix {
	src := l.src
	eol := if src.contains('\r\n') { '\r\n' } else { '\n' }
	mut insertions := []IxInsertion{}
	mut removals := []IxOrderEdit{}
	for move in moves {
		target, entry := entries[move.target], entries[move.entry]
		if l.is_same(&target, &entry) {
			continue
		}
		target_root, root := l.root_of(target.node), l.root_of(entry.node)
		if !l.can_reorder(target_root, root, force_fix, is_exports) {
			continue
		}
		at := if before { l.insertion_start(target_root) } else { l.line_end(target_root) }
		mut known := false
		for mut insertion in insertions {
			if insertion.at == at {
				insertion.entries << entry
				known = true
				break
			}
		}
		if !known {
			insertions << IxInsertion{at, [entry]}
		}
		moved := l.moved_range(root)
		removals << IxOrderEdit{moved.start, moved.end, moved.removal}
	}
	if removals.len == 0 {
		return []
	}
	mut edits := []IxOrderEdit{}
	for insertion in insertions {
		at := insertion.at
		mut sorted := insertion.entries.clone()
		for i in 1 .. sorted.len {
			for j := i; j > 0 && (if before {
				sorted[j].rank < sorted[j - 1].rank
			} else {
				sorted[j].rank > sorted[j - 1].rank
			}); j-- {
				sorted[j], sorted[j - 1] = sorted[j - 1], sorted[j]
			}
		}
		starts_line := l.is_first_on_line(at)
		mut code := if at > 0 && src[at - 1] != `\n` && !before { eol } else { '' }
		for i, entry in sorted {
			moved := l.moved_range(l.root_of(entry.node))
			line := if moved.code.ends_with('\n') { moved.code } else { moved.code + eol }
			if starts_line || !before {
				code += line
			} else {
				code += (if i == 0 { '' } else { l.indentation(at) }) + sfcs_trim_start(line)
			}
		}
		if before && !starts_line {
			code += l.indentation(at)
		}
		edits << IxOrderEdit{at, at, code}
	}
	edits << removals
	edits = ix_stable_sorted(edits, fn (a &IxOrderEdit, b &IxOrderEdit) int {
		return if a.start != b.start { a.start - b.start } else { a.end - b.end }
	})
	start := edits[0].start
	mut end := start
	for edit in edits {
		end = math.max(end, edit.end)
	}
	mut cursor := start
	mut text := ''
	for edit in edits {
		// Imports on one line share what is between them, and each of them moves on its own.
		if edit.start < cursor {
			return []
		}
		text += src[cursor..edit.start] + edit.code
		cursor = edit.end
	}
	return [fix_replace_range(start, end, text + src[cursor..end])]
}

// ix_stable_sorted is Array#sort: the items that compare as equal keep their order.
fn ix_stable_sorted[T](items []T, compare fn (a &T, b &T) int) []T {
	if items.len < 2 {
		return items
	}
	mid := items.len / 2
	left := ix_stable_sorted(items[..mid].clone(), compare)
	right := ix_stable_sorted(items[mid..].clone(), compare)
	mut out := []T{cap: items.len}
	mut i, mut j := 0, 0
	for i < left.len && j < right.len {
		if compare(&right[j], &left[i]) < 0 {
			out << right[j]
			j++
		} else {
			out << left[i]
			i++
		}
	}
	out << left[i..]
	out << right[j..]
	return out
}

// report_moved ports fixOutOfOrder.
fn (mut l IxOrderLint) report_moved(mut entries []IxEntry, move IxMove, before bool, category IxOrderCategory, force_fix bool, shared []Fix) ! {
	if entries[move.target].display == entries[move.entry].display {
		for i in [move.target, move.entry] {
			if entries[i].alias != '' {
				entries[i].display += ' as ${entries[i].alias}'
			}
		}
	}
	first, second := entries[move.target], entries[move.entry]
	if l.is_same(&first, &second) {
		return
	}
	order := if before { 'before' } else { 'after' }
	mut fixes := []Fix{}
	if category == .named {
		fixes = l.named_fix(first.node, second.node, before)
	} else if l.can_reorder(l.root_of(first.node), l.root_of(second.node), force_fix,
		category == .exports) {
		fixes = if shared.len > 0 {
			shared.clone()
		} else {
			l.move_all_fix(entries, [move], before, category == .exports, force_fix)
		}
	}
	l.report(second.node, 'order', {
		'firstImport':  '${l.description(&first)} of `${first.display}`'
		'secondImport': '`${second.display}` ${l.description(&second)}'
		'order':        order
	}, fixes)!
}

fn (mut l IxOrderLint) report(node int, message_id string, data map[string]string, fixes []Fix) ! {
	l.findings << l.checker.with_fixes(Finding{
		stmt:       l.checker.es_tree_position(l.t, node)
		message_id: message_id
		data:       data
	}, fixes)!
}

// named_fix is the fix of two names of one `{…}`.
fn (l &IxOrderLint) named_fix(first int, second int, before bool) []Fix {
	// findSpecifierStart and findSpecifierEnd: between the commas or the braces.
	first_before := l.tokens.before(l.start(first), false) or { return [] }
	first_after := l.tokens.after(l.end(first), false) or { return [] }
	second_before := l.tokens.before(l.start(second), false) or { return [] }
	second_after := l.tokens.after(l.end(second), false) or { return [] }
	first_start, first_end := first_before.end, first_after.start
	second_start, second_end := second_before.end, second_after.start
	first_code := l.slice(first_start, l.end(first))
	first_trivia := l.slice(l.end(first), first_end)
	second_code := l.slice(second_start, l.end(second))
	second_trivia := l.slice(l.end(second), second_end)
	if before {
		trimmed := sfcs_trim_end(second_trivia)
		gap := l.slice(first_end, second_start - 1)
		blanks := second_trivia[trimmed.len..]
		return [
			fix_replace_range(first_start, second_end, '${second_code},${trimmed}${first_code}${first_trivia}${gap}${blanks}'),
		]
	}
	trimmed := sfcs_trim_end(first_trivia)
	gap := l.slice(second_end + 1, first_start)
	blanks := first_trivia[trimmed.len..]
	return [
		fix_replace_range(second_start, first_end, '${gap}${first_code},${trimmed}${second_code}${blanks}'),
	]
}

// ix_out_of_order ports findOutOfOrder, with indexes.
fn ix_out_of_order(entries []IxEntry) []int {
	mut out := []int{}
	mut most := if entries.len > 0 { entries[0].rank } else { 0 }
	for i, entry in entries {
		if entry.rank < most {
			out << i
		}
		if most < entry.rank {
			most = entry.rank
		}
	}
	return out
}

// report_order ports makeOutOfOrderReport and reportOutOfOrder.
fn (mut l IxOrderLint) report_order(given []IxEntry, category IxOrderCategory, force_fix bool) ! {
	mut entries := given.clone()
	mut misplaced := ix_out_of_order(entries)
	if misplaced.len == 0 {
		return
	}
	mut reversed := entries.reverse()
	for mut entry in reversed {
		entry.rank = -entry.rank
	}
	other := ix_out_of_order(reversed)
	before := other.len >= misplaced.len
	if !before {
		entries = reversed.clone()
		misplaced = other.clone()
	}
	mut moves := []IxMove{}
	for i in misplaced {
		for target, entry in entries {
			if entry.rank > entries[i].rank {
				moves << IxMove{target, i}
				break
			}
		}
	}
	shared := if category == .named || l.may_disable() {
		[]Fix{}
	} else {
		l.move_all_fix(entries, moves, before, category == .exports, force_fix)
	}
	for move in moves {
		l.report_moved(mut entries, move, before, category, force_fix, shared)!
	}
}

fn ix_compare_text(a string, b string) int {
	if a == b {
		return 0
	}
	return if utf16_less(a, b) { -1 } else { 1 }
}

// ix_compare_names ports the comparison of two names of importsSorter.
fn ix_compare_names(a string, b string) int {
	if !a.contains('/') && !b.contains('/') {
		return ix_compare_text(a, b)
	}
	x, y := a.split('/'), b.split('/')
	for i in 0 .. math.min(x.len, y.len) {
		if i == 0 && x[i] in ['.', '..'] && y[i] in ['.', '..'] {
			if x[i] != y[i] {
				return ix_compare_text(a, b)
			}
			continue
		}
		result := ix_compare_text(x[i], y[i])
		if result != 0 {
			return result
		}
	}
	return if x.len == y.len {
		0
	} else if x.len < y.len {
		-1
	} else {
		1
	}
}

// alphabetize ports mutateRanksToAlphabetize, for the entries at `which`.
fn (l &IxOrderLint) alphabetize(mut entries []IxEntry, which []int) {
	t, options := l.t, l.options
	items := entries.clone()
	texts := items.map(if options.case_insensitive { vue_js_to_lower(it.value) } else { it.value })
	sorted := ix_stable_sorted(which, fn [t, options, items, texts] (a &int, b &int) int {
		x, y := items[*a], items[*b]
		if x.rank != y.rank {
			return if x.rank < y.rank { -1 } else { 1 }
		}
		mut result := ix_compare_names(texts[*a], texts[*b])
		if options.alphabetize != 'asc' {
			result = -result
		}
		if result == 0 && options.kind_order != 'ignore' {
			result = ix_compare_text(t.string_of(x.node, .import_kind) or { 'value' },
				t.string_of(y.node, .import_kind) or { 'value' })
			if options.kind_order != 'asc' {
				result = -result
			}
		}
		return result
	})
	key := fn [t] (entry &IxEntry) string {
		return '${entry.value}|${t.string_of(entry.node, .import_kind) or { 'undefined' }}'
	}
	mut ranks := map[string]f64{}
	for i, at in sorted {
		ranks[key(&items[at])] = items[at].rank + i
	}
	for at in which {
		entries[at].rank = ranks[key(&items[at])]
	}
}

// report_named ports makeNamedOrderReport.
fn (mut l IxOrderLint) report_named(given []IxEntry) ! {
	if given.len < 2 {
		return
	}
	mut entries := given.clone()
	for mut entry in entries {
		kind := l.t.string_of(entry.node, if entry.kind == .export {
			estree.Key.export_kind
		} else {
			estree.Key.import_kind
		}) or { 'value' }
		at := l.options.named_groups.index(kind)
		entry.rank = if at < 0 { l.options.named_groups.len } else { at }
		entry.display = entry.value
		entry.value = '${entry.value}:${entry.alias}'
	}
	if l.options.alphabetize != 'ignore' {
		l.alphabetize(mut entries, []int{len: entries.len, init: index})
	}
	l.report_order(entries, .named, false)!
}

// named_properties are the entries of `{a, b: c}`, none when it has anything else.
fn (l &IxOrderLint) named_properties(object int, kind IxEntryKind) []IxEntry {
	t := l.t
	mut out := []IxEntry{}
	for property in t.list(object, .properties) or { []int{} } {
		key := prm_child(t, property, .key)
		value := prm_child(t, property, .value)
		if key < 0 || value < 0 || t.typ(key) != .identifier || t.typ(value) != .identifier {
			return []
		}
		out << IxEntry{
			node:  property
			kind:  kind
			value: prm_name(t, key)
			alias: if l.start(key) != l.start(value) { prm_name(t, value) } else { '' }
		}
	}
	return out
}

// is_free ports the scopes of isCJSExports: nothing has that name in the scope of the node.
fn (mut l IxOrderLint) is_free(node int, name string) bool {
	tree := l.checker.scope_tree(l.t.nodes[l.t.root].ts)
	ts_node := l.t.ts_node(node) or { return true }
	for variable in tree.scopes[tree.get_scope(ts_node)].variables {
		if tree.variables[variable].name == name {
			return false
		}
	}
	return true
}

// is_cjs_exports ports isCJSExports.
fn (mut l IxOrderLint) is_cjs_exports(node int) bool {
	t := l.t
	if t.typ(node) == .member_expression {
		object, property := prm_child(t, node, .object), prm_child(t, node, .property)
		return t.typ(object) == .identifier && t.typ(property) == .identifier
			&& prm_name(t, object) == 'module' && prm_name(t, property) == 'exports'
			&& l.is_free(node, 'module')
	}
	return t.typ(node) == .identifier && prm_name(t, node) == 'exports'
		&& l.is_free(node, 'exports')
}

// cjs_export_name ports getNamedCJSExports: the names after `exports` or `module.exports`, '' without
// them.
fn (mut l IxOrderLint) cjs_export_name(node int) string {
	t := l.t
	mut parts := []string{}
	mut root := node
	mut parent := -1
	for t.typ(root) == .member_expression {
		property := prm_child(t, root, .property)
		if t.typ(property) != .identifier {
			return ''
		}
		parts.prepend(prm_name(t, property))
		parent = root
		root = prm_child(t, root, .object)
	}
	if parent < 0 {
		return ''
	}
	if l.is_cjs_exports(root) {
		return parts.join('.')
	}
	if l.is_cjs_exports(parent) {
		return parts[1..].join('.')
	}
	return ''
}

// require_block ports getRequireBlock: the program, for `const foo = require('foo').bar()`.
fn (l &IxOrderLint) require_block(node int) int {
	t := l.t
	mut at := node
	for {
		parent := t.nodes[at].parent
		if parent < 0 {
			return -1
		}
		if (t.typ(parent) == .member_expression && prm_child(t, parent, .object) == at)
			|| (t.typ(parent) == .call_expression && prm_child(t, parent, .callee) == at) {
			at = parent
			continue
		}
		if t.typ(parent) != .variable_declarator {
			return -1
		}
		declaration := t.nodes[parent].parent
		// The parent is a SvelteScriptElement in a .svelte file.
		return if t.typ(declaration) == .variable_declaration
			&& t.nodes[declaration].parent == t.root && !l.checker.is_svelte() {
			t.root
		} else {
			-1
		}
	}
	return -1
}

// is_unassigned ports isUnassignedImport.
fn (l &IxOrderLint) is_unassigned(entry &IxEntry) bool {
	return l.t.typ(entry.node) == .import_declaration && ix_specifiers(l.t, entry.node).len == 0
}

// blank_lines_between counts the empty lines between two imports.
fn (l &IxOrderLint) blank_lines_between(previous int, current int) int {
	starts := if l.t.text_lines.len > 0 { l.t.text_lines } else { l.t.line_starts }
	mut count := 0
	for line in l.line(l.end(previous)) .. l.line(l.start(current)) - 1 {
		end := if line + 1 < starts.len { starts[line + 1] } else { l.src.len }
		if js_trim(l.slice(starts[line], end)) == '' {
			count++
		}
	}
	return count
}

// report_lines ports makeNewlinesBetweenReport.
fn (mut l IxOrderLint) report_lines(entries []IxEntry, sorts_types bool) ! {
	o := l.options
	inside := 'always-and-inside-groups'
	for i in 1 .. entries.len {
		previous, current := entries[i - 1], entries[i]
		can_fix := !(o.unassigned_top && (l.is_unassigned(&previous) || l.is_unassigned(&current)))
		blank := l.blank_lines_between(previous.node, current.node)
		starts_group := current.rank != previous.rank && current.rank - 1 >= previous.rank
		is_type := ix_is_type_import(l.t, current.node)
		is_boundary := sorts_types && is_type != ix_is_type_import(l.t, previous.node)
		is_relevant_type := is_type && sorts_types
		has_island := sorts_types && o.islands && (previous.is_multiline || current.is_multiline)
		newlines := if has_island && o.newlines == 'never' { inside } else { o.newlines }
		type_newlines := if o.type_newlines == 'never'
			&& (has_island || (sorts_types && o.islands && is_boundary)) {
			inside
		} else {
			o.type_newlines
		}
		governing := if is_boundary || is_relevant_type { type_newlines } else { newlines }
		if governing == 'ignore' {
			continue
		}
		asks_line := governing in ['always', inside]
			|| (is_boundary && newlines in ['always', inside])
		no_line_within := governing != inside
		no_line_between := !sorts_types || !is_boundary
			|| (type_newlines == 'never' && newlines !in ['always', inside])
		same_group := if o.distinct_group {
			current.rank == previous.rank
		} else {
			!starts_group
		}
		mut reported := false
		if asks_line {
			if current.rank != previous.rank && blank == 0 {
				if o.distinct_group || starts_group {
					reported = true
					l.report_line(previous, current, 'oneLineBetweenGroups', can_fix)!
				}
			} else if blank > 0 && no_line_within && same_group {
				reported = true
				l.report_line(previous, current, 'noLineWithinGroup', can_fix)!
			}
		} else if blank > 0 && no_line_between {
			reported = true
			l.report_line(previous, current, 'noLineBetweenGroups', can_fix)!
		}
		if reported || !o.islands {
			continue
		}
		if blank == 0 && current.is_multiline {
			l.report_line(previous, current, 'oneLineBetweenTheMultiLineImport', can_fix)!
		} else if blank == 0 && previous.is_multiline {
			l.report_line(previous, current, 'oneLineBetweenThisMultiLineImport', can_fix)!
		} else if blank > 0 && !previous.is_multiline && !current.is_multiline && same_group {
			l.report_line(previous, current, 'noLineBetweenSingleLineImport', can_fix)!
		}
	}
}

// report_line tells about the lines between two imports: the messages `oneLine…` add one, the others
// take the empty ones away.
fn (mut l IxOrderLint) report_line(previous IxEntry, current IxEntry, message_id string, can_fix bool) ! {
	mut fixes := []Fix{}
	root := l.root_of(previous.node)
	if can_fix && message_id.starts_with('oneLine') {
		fixes << fix_insert_at(l.end_of_comments(root), '\n')
	} else if can_fix {
		start, end := l.line_end(root), l.line_start(l.root_of(current.node))
		if js_trim(l.slice(start, end)) == '' {
			fixes << fix_remove_range(start, end)
		}
	}
	l.report(previous.node, message_id, map[string]string{}, fixes)!
}

// ix_order_rank ports computeRank; -1 for a module of no group.
fn (mut c Checker) ix_order_rank(o &IxOrder, ranks &IxRanks, mut modules IxModules, entry &IxEntry, is_type bool, sorts_types bool) !f64 {
	kind := if entry.kind == .object {
		'object'
	} else if is_type && ranks.types_in_list && !sorts_types {
		'type'
	} else {
		modules.kind(entry.value).str()
	}
	mut rank := -1.0
	mut found := false
	if kind !in o.excluded && !(is_type && ranks.types_in_list && 'type' in o.excluded) {
		for group in o.path_groups {
			if c.ix_minimatch(entry.value, group.pattern, group.options)! {
				rank = ranks.groups[group.group] or { 0 } + group.position / o.max_position
				found = true
				break
			}
		}
	}
	if !found {
		rank = ranks.groups[kind] or { return -1 }
	}
	if is_type && sorts_types {
		rank = ranks.groups['type'] or { 0 } + rank / 10
	}
	if entry.kind !in [.import_, .object] {
		rank += 100
	}
	return rank
}

fn (mut c Checker) lint_import_x_order(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	options := ix_order_options(c.rule_options(import_x_order))!
	t := c.es_tree(root, abs_path) or { return []Finding{} }
	ranks := ix_order_ranks(options.groups) or {
		return [
			Finding{
				stmt:       c.ix_program_position(t)
				message_id: 'error'
				data:       {
					'error': err.msg()
				}
			},
		]
	}
	mut modules := c.ix_modules_of(abs_path) or { return []Finding{} }
	sorts_types := ranks.types_in_list && options.sort_types
	mut l := IxOrderLint{
		t:       t
		tokens:  c.un_tokens(t)
		src:     c.src
		options: &options
		leading: c.ix_leading()!
		checker: c
	}
	mut imports := []IxBlock{}
	mut exports := []IxBlock{}
	mut types := [estree.NodeType.import_declaration, .ts_import_equals_declaration, .call_expression]
	if options.named_requires {
		types << .variable_declarator
	}
	if options.named_exports {
		types << .export_named_declaration
	}
	if options.named_cjs {
		types << .assignment_expression
	}
	for node in ix_nodes(t, types) {
		stats.checked++
		match t.typ(node) {
			.import_declaration, .ts_import_equals_declaration, .call_expression {
				mut entry := IxEntry{
					node: node
				}
				mut block := c.ix_container(t, node)
				mut whole := node // what tells whether the import has several lines
				mut is_top := false
				if t.typ(node) == .import_declaration {
					specifiers := ix_specifiers(t, node)
					if specifiers.len == 0 && !options.unassigned {
						continue
					}
					is_top = specifiers.len == 0 && options.unassigned_top
					entry.value = ix_source_value(t, node)
					entry.display = entry.value
				} else if t.typ(node) == .ts_import_equals_declaration {
					reference := prm_child(t, node, .module_reference)
					if t.typ(reference) == .ts_external_module_reference {
						entry.value = ix_string(t, prm_child(t, reference, .expression)) or { '' }
						entry.display = entry.value
					} else {
						entry = IxEntry{
							node:    node
							kind:    .object
							display: c.src[l.start(reference)..l.end(reference)]
						}
					}
				} else {
					if !ix_is_static_require(t, node) {
						continue
					}
					block = l.require_block(node)
					if block < 0 {
						continue
					}
					args := t.list(node, .arguments) or { continue }
					value := ix_string(t, args[0]) or { continue }
					entry = IxEntry{
						node:    node
						kind:    .require
						value:   value
						display: value
					}
					declaration := t.nodes[t.nodes[node].parent].parent
					if declaration >= 0 && t.typ(declaration) == .variable_declaration {
						whole = declaration
					}
				}
				at := ix_block(mut imports, block)
				rank := if is_top {
					math.inf(-1)
				} else {
					c.ix_order_rank(&options, &ranks, mut modules, &entry, ix_is_type_import(t,
						node), sorts_types)!
				}
				if rank != -1 {
					entry.rank = rank
					entry.is_multiline = l.line(l.start(whole)) != l.line(l.end(whole))
					imports[at].entries << entry
				}
				if options.named_imports && t.typ(node) == .import_declaration {
					mut named := []IxEntry{}
					for specifier in ix_specifiers(t, node) {
						if t.typ(specifier) != .import_specifier {
							continue
						}
						imported, local := prm_child(t, specifier, .imported), prm_child(t,
							specifier, .local)
						named << IxEntry{
							node:  specifier
							value: ix_value(t, imported)
							alias: if l.start(local) != l.start(imported) {
								prm_name(t, local)
							} else {
								''
							}
						}
					}
					l.report_named(named)!
				}
			}
			.variable_declarator {
				id := prm_child(t, node, .id)
				if t.typ(id) == .object_pattern && ix_is_require_call(t, prm_child(t, node, .init)) {
					l.report_named(l.named_properties(id, .require))!
				}
			}
			.export_named_declaration {
				mut named := []IxEntry{}
				for specifier in ix_specifiers(t, node) {
					local, exported := prm_child(t, specifier, .local), prm_child(t, specifier,
						.exported)
					named << IxEntry{
						node:  specifier
						kind:  .export
						value: ix_value(t, local)
						alias: if l.start(local) != l.start(exported) {
							ix_value(t, exported)
						} else {
							''
						}
					}
				}
				l.report_named(named)!
			}
			else {
				parent := t.nodes[node].parent
				if t.typ(parent) != .expression_statement {
					continue
				}
				left, right := prm_child(t, node, .left), prm_child(t, node, .right)
				if l.is_cjs_exports(left) {
					if t.typ(right) == .object_expression {
						l.report_named(l.named_properties(right, .export))!
					}
					continue
				}
				name := l.cjs_export_name(left)
				if name != '' {
					exports[ix_block(mut exports, c.ix_container(t, parent))].entries << IxEntry{
						node:    node
						kind:    .export
						value:   name
						display: name
					}
				}
			}
		}
	}
	for mut block in imports {
		if options.newlines != 'ignore' || options.type_newlines != 'ignore' {
			l.report_lines(block.entries, sorts_types)!
		}
		if options.alphabetize != 'ignore' {
			mut which := []int{}
			for i, entry in block.entries {
				if !options.unassigned_top || !l.is_unassigned(&entry) {
					which << i
				}
			}
			l.alphabetize(mut block.entries, which)
		}
		l.report_order(block.entries, .import_, options.force_fix)!
	}
	if options.alphabetize != 'ignore' {
		for mut block in exports {
			l.alphabetize(mut block.entries, []int{len: block.entries.len, init: index})
			l.report_order(block.entries, .exports, false)!
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return modules.finish(l.findings)
}
