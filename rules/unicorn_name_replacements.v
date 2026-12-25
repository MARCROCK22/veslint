module rules

import estree
import importx
import json2
import time
import treesitter { Ident }

// Port of the `unicorn/name-replacements` rule of eslint-plugin-unicorn 81.0.2, with its options, its
// fix and its suggestions.

const unnr_messages = {
	'replace':    'The {{nameTypeText}} `{{discouragedName}}` should be named `{{replacement}}`. A more descriptive name will do too.'
	'suggestion': 'Please rename the {{nameTypeText}} `{{discouragedName}}`. Suggested names are: {{replacementsText}}. A more descriptive name will do too.'
	'rename':     'Rename to `{{replacement}}`.'
}

// defaultReplacements of shared/name-replacements.js.
const unnr_default_replacements = {
	'acc':           ['accumulator']
	'application':   ['app']
	'applications':  ['apps']
	'arg':           ['argument']
	'args':          ['arguments']
	'arr':           ['array']
	'attr':          ['attribute']
	'attrs':         ['attributes']
	'btn':           ['button']
	'buf':           ['buffer']
	'cb':            ['callback']
	'cfg':           ['config']
	'cmd':           ['command']
	'conf':          ['config']
	'configuration': ['config']
	'ctx':           ['context']
	'cur':           ['current']
	'curr':          ['current']
	'db':            ['database']
	'decl':          ['declaration']
	'decls':         ['declarations']
	'def':           ['defer', 'deferred', 'define', 'definition']
	'dep':           ['dependency']
	'deps':          ['dependencies']
	'dest':          ['destination']
	'dev':           ['development']
	'dir':           ['direction', 'directory']
	'dirs':          ['directories']
	'dist':          ['distribution']
	'doc':           ['document']
	'docs':          ['documentation', 'documents']
	'dst':           ['daylightSavingTime', 'destination', 'distribution']
	'e':             ['error', 'event']
	'el':            ['element']
	'elem':          ['element']
	'elems':         ['elements']
	'env':           ['environment']
	'envs':          ['environments']
	'err':           ['error']
	'ev':            ['event']
	'evt':           ['event']
	'expr':          ['expression']
	'exprs':         ['expressions']
	'ext':           ['extension']
	'exts':          ['extensions']
	'fn':            ['function']
	'func':          ['function']
	'i':             ['index']
	'ident':         ['identifier']
	'idents':        ['identifiers']
	'idx':           ['index']
	'j':             ['index']
	'len':           ['length']
	'lib':           ['library']
	'mod':           ['module']
	'msg':           ['message']
	'num':           ['number']
	'obj':           ['object']
	'opts':          ['options']
	'param':         ['parameter']
	'params':        ['parameters']
	'perf':          ['performance']
	'pkg':           ['package']
	'prev':          ['previous']
	'prod':          ['production']
	'prop':          ['property']
	'props':         ['properties']
	'proto':         ['prototype']
	'ref':           ['reference']
	'refs':          ['references']
	'rel':           ['related', 'relationship', 'relative']
	'repo':          ['repository']
	'req':           ['request']
	'res':           ['resource', 'response', 'result']
	'ret':           ['returnValue']
	'retval':        ['returnValue']
	'sep':           ['separator']
	'src':           ['source']
	'stdDev':        ['standardDeviation']
	'stmt':          ['statement']
	'stmts':         ['statements']
	'str':           ['string']
	'tbl':           ['table']
	'temp':          ['temporary']
	'tit':           ['title']
	'tmp':           ['temporary']
	'util':          ['utility']
	'utils':         ['utilities']
	'val':           ['value']
	'var':           ['variable']
	'vars':          ['variables']
	'ver':           ['version']
}

// defaultAllowList: names of React, Next.js, Ember, Vite, Node.js, npm and Jest.
const unnr_default_allow_list = ['defaultProps', 'devDependencies', 'EmberENV',
	'getDerivedStateFromProps', 'getInitialProps', 'getServerSideProps', 'getStaticProps',
	'ImportMetaEnv', 'iOS', 'ProcessEnv', 'propTypes', 'setupFilesAfterEnv']

// defaultIgnore: regular expressions without a special character.
const unnr_default_ignore = ['i18n', 'l10n', 'a11y', 'e2e', 'jQuery', 'vite-env']

struct UnnrOptions {
	check_properties           bool
	check_variables            bool = true
	default_and_namespace      UnnamesCheckImports
	shorthand_imports          UnnamesCheckImports
	check_shorthand_properties bool
	check_filenames            bool = true
	extend_replacements        bool = true
	extend_allow_list          bool = true
	// The replacements of the names the option `replacements` has, with the default ones of each.
	replacements map[string][]string
	allow_list   map[string]bool
	options      OptionObject
}

fn unnr_options(options []json2.Any) !UnnrOptions {
	o := option_object(unicorn_name_replacements, options, ['checkProperties', 'checkVariables',
		'checkDefaultAndNamespaceImports', 'checkShorthandImports', 'checkShorthandProperties',
		'checkFilenames', 'extendDefaultReplacements', 'replacements', 'extendDefaultAllowList',
		'allowList', 'ignore'])!
	extend := unnames_bool(o, 'extendDefaultReplacements', true)!
	mut replacements := map[string][]string{}
	for name, written in unnames_object(o, 'replacements')! {
		mut chosen := if extend {
			unnr_default_replacements[name] or { []string{} }
		} else {
			[]string{}
		}
		if written is bool && !written {
			chosen = []string{}
		} else if written is map[string]json2.Any {
			for replacement, is_chosen in written {
				if is_chosen !is bool {
					return error('option `replacements` of `${unicorn_name_replacements}` must have true or false for each replacement')
				}
				chosen = chosen.filter(it != replacement)
				if is_chosen.bool() {
					chosen << replacement
				}
			}
		} else {
			return error('option `replacements` of `${unicorn_name_replacements}` must map names to an object or false')
		}
		replacements[name] = chosen
	}
	mut allow_list := map[string]bool{}
	for name, allowed in unnames_object(o, 'allowList')! {
		if allowed !is bool {
			return error('option `allowList` of `${unicorn_name_replacements}` must map names to true or false')
		}
		allow_list[name] = allowed.bool()
	}
	return UnnrOptions{
		check_properties:           o.bool_value('checkProperties')!
		check_variables:            unnames_bool(o, 'checkVariables', true)!
		default_and_namespace:      unnames_check_imports(o, 'checkDefaultAndNamespaceImports')!
		shorthand_imports:          unnames_check_imports(o, 'checkShorthandImports')!
		check_shorthand_properties: o.bool_value('checkShorthandProperties')!
		check_filenames:            unnames_bool(o, 'checkFilenames', true)!
		extend_replacements:        extend
		extend_allow_list:          unnames_bool(o, 'extendDefaultAllowList', true)!
		replacements:               replacements
		allow_list:                 allow_list
		options:                    o
	}
}

// UnnrCachedOptions are the options of the rule for the options it was written with, and the regular
// expressions of `ignore`.
struct UnnrCachedOptions {
	written []json2.Any
	options &UnnrOptions
	ignore  []UncRegexp
}

// unnr_cached_options is unnr_options with the regular expressions of `ignore`, read once for each
// set of options (unccw_cached_options).
fn (mut c Checker) unnr_cached_options(options []json2.Any) !UnnrCachedOptions {
	for cached in c.unnr_options_cache {
		if same_options(cached.written, options) {
			return cached
		}
	}
	read := unnr_options(options)!
	cached := UnnrCachedOptions{
		written: options
		options: &read
		ignore:  c.unc_option_regexps(read.options, 'ignore')!
	}
	c.unnr_options_cache << cached
	return cached
}

// replacements_of is `replacements.get(word)`, none without one.
fn (o &UnnrOptions) replacements_of(word string) ?[]string {
	if own := o.replacements[word] {
		return own
	}
	if o.extend_replacements {
		if found := unnr_default_replacements[word] {
			return found
		}
	}
	return none
}

fn (o &UnnrOptions) is_allowed(word string) bool {
	return o.allow_list[word] or { o.extend_allow_list && word in unnr_default_allow_list }
}

// word_replacements ports getWordReplacements.
fn (o &UnnrOptions) word_replacements(word string) []string {
	// The capital form of a word is a name of its own in the option.
	found := o.replacements_of(unnames_lower_first(word)) or {
		o.replacements_of(word) or {
			o.replacements_of(unnames_upper_first(word)) or { return [] }
		}
	}
	if found.len == 0 || unnames_is_upper_case(word) || o.is_allowed(word) {
		return []
	}
	is_upper := unnames_is_upper_first(word)
	mut out := []string{cap: found.len}
	for replacement in found {
		out << if is_upper {
			unnames_upper_first(replacement)
		} else {
			unnames_lower_first(replacement)
		}
	}
	out.sort_with_compare(fn (a &string, b &string) int {
		return js_locale_compare(*a, *b)
	})
	return out
}

struct UnnrReplacements {
	total int
mut:
	samples []string
}

// unnr_words ports `name.split(/(?=\P{Lowercase_Letter})|(?<=\P{Letter})/u)`.
fn (mut c Checker) unnr_words(name string) []string {
	mut words := []string{}
	mut start := 0
	mut offset := 0
	mut previous := ''
	for r in name.runes() {
		text := r.str()
		if offset > 0 && (!c.unnr_is_lower(text) || !c.unnr_is_letter(previous)) {
			words << name[start..offset]
			start = offset
		}
		offset += text.len
		previous = text
	}
	words << name[start..]
	return words
}

fn (mut c Checker) unnr_is_lower(character string) bool {
	return if character[0] < 0x80 {
		character[0] >= `a` && character[0] <= `z`
	} else {
		c.unnames_matches(r'^\p{Ll}', character)
	}
}

fn (mut c Checker) unnr_is_letter(character string) bool {
	return if character[0] < 0x80 {
		character[0].is_letter()
	} else {
		c.unnames_matches(r'^\p{L}', character)
	}
}

const unnr_limit = 3

// unnr_name_replacements ports getNameReplacements: the names a name may have, three at most, and how
// many there are.
fn (mut c Checker) unnr_name_replacements(name string, o &UnnrOptions, ignore []UncRegexp) UnnrReplacements {
	if unnames_is_upper_case(name) || o.is_allowed(name)
		|| unnr_default_ignore.any(name.contains(it)) || unc_matches_any_regexp(name, ignore) {
		return UnnrReplacements{}
	}
	exact := o.word_replacements(name)
	if exact.len > 0 {
		return UnnrReplacements{
			total:   exact.len
			samples: if exact.len > unnr_limit { exact[..unnr_limit].clone() } else { exact }
		}
	}
	// A name in lower case is one word.
	if unnames_is_ascii_letters(name, false) {
		return UnnrReplacements{}
	}
	mut found := false
	mut combinations := [][]string{}
	// More than a hundred names are told apart nowhere.
	mut total := 1
	for word in c.unnr_words(name) {
		replacements := o.word_replacements(word)
		if replacements.len > 0 {
			found = true
			combinations << replacements
			if total < 1000 {
				total *= replacements.len
			}
		} else {
			combinations << [word]
		}
	}
	if !found {
		return UnnrReplacements{}
	}
	// cartesianProductSamples
	mut samples := []string{}
	length := if total < unnr_limit { total } else { unnr_limit }
	for index in 0 .. length {
		mut remaining := index
		mut parts := []string{len: combinations.len}
		for k := combinations.len - 1; k >= 0; k-- {
			parts[k] = combinations[k][remaining % combinations[k].len]
			remaining /= combinations[k].len
		}
		// `retVal`: `returnValue`, not `returnValueValue`.
		for k := parts.len - 1; k > 0; k-- {
			if unnames_is_ascii_letters(parts[k], true) && parts[k - 1].ends_with(parts[k]) {
				parts.delete(k)
			}
		}
		samples << parts.join('')
	}
	return UnnrReplacements{
		total:   total
		samples: samples
	}
}

// unnr_finding ports getMessage.
fn unnr_finding(position Ident, name string, replacements UnnrReplacements, kind string) Finding {
	if replacements.total == 1 {
		return Finding{
			stmt:       position
			message_id: 'replace'
			data:       {
				'nameTypeText':    kind
				'discouragedName': name
				'replacement':     replacements.samples[0]
			}
		}
	}
	mut text := replacements.samples.map('`' + it + '`').join(', ')
	omitted := replacements.total - replacements.samples.len
	if omitted > 0 {
		count := if omitted > 99 { '99+' } else { omitted.str() }
		text += ', ... (${count} more omitted)'
	}
	return Finding{
		stmt:       position
		message_id: 'suggestion'
		data:       {
			'nameTypeText':     kind
			'discouragedName':  name
			'replacementsText': text
		}
	}
}

const unnr_comment_parent_types = [estree.NodeType.assignment_expression, .export_default_declaration,
	.export_named_declaration, .expression_statement, .method_definition, .property,
	.property_definition, .ts_abstract_method_definition, .ts_abstract_property_definition,
	.ts_property_signature, .ts_type_alias_declaration, .ts_type_annotation, .variable_declaration,
	.variable_declarator]

const unnr_function_like_types = [estree.NodeType.function_declaration, .function_expression,
	.arrow_function_expression, .ts_call_signature_declaration, .ts_construct_signature_declaration,
	.ts_constructor_type, .ts_declare_function, .ts_empty_body_function_expression, .ts_function_type,
	.ts_method_signature]

// unnr_attached_comment ports findAttachedComment: the comment before a node or the declaration it is
// in, on its line or on the line before.
fn unnr_attached_comment(t &estree.EsTree, tokens &SourceTokens, node int) ?SourceToken {
	mut commentable := node
	for commentable >= 0 {
		start := t.nodes[commentable].start
		if previous := tokens.before(start, true) {
			if previous.kind in [.block_comment, .line_comment] {
				end_line, _ := t.line_column(previous.end)
				start_line, _ := t.line_column(start)
				if end_line < start_line - 1 {
					return none
				}
				return previous
			}
		}
		parent := t.nodes[commentable].parent
		if parent < 0 || t.typ(parent) !in unnr_comment_parent_types {
			return none
		}
		commentable = parent
	}
	return none
}

// unnr_has_param_comment ports hasAttachedJSDocumentParameterComment.
fn (c &Checker) unnr_has_param_comment(t &estree.EsTree, tokens &SourceTokens, node int) bool {
	comment := unnr_attached_comment(t, tokens, node) or { return false }
	if comment.kind != .block_comment {
		return false
	}
	text := c.unb_comment_value(comment)
	if !js_trim(text).starts_with('*') {
		return false
	}
	// `/@param\b/u`
	mut from := 0
	for from < text.len {
		at := text.index_after('@param', from) or { return false }
		end := at + '@param'.len
		if end >= text.len || !(text[end].is_alnum() || text[end] == `_`) {
			return true
		}
		from = end
	}
	return false
}

// unnr_should_fix_parameter ports shouldFixParameter: false for a parameter property, and for a
// parameter a JSDoc comment may name.
fn (c &Checker) unnr_should_fix_parameter(t &estree.EsTree, tokens &SourceTokens, is_parameter bool, name int) bool {
	if !is_parameter {
		return true
	}
	if unnames_is_ts_parameter_property_name(t, name) {
		return false
	}
	mut function := t.nodes[name].parent
	for function >= 0 && t.typ(function) !in unnr_function_like_types {
		function = t.nodes[function].parent
	}
	return function < 0 || !c.unnr_has_param_comment(t, tokens, function)
}

fn (mut c Checker) lint_unicorn_name_replacements(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	cached := c.unnr_cached_options(c.rule_options(unicorn_name_replacements))!
	o := cached.options
	ignore := cached.ignore
	t := c.es_tree(root, abs_path) or { return findings }
	if o.check_filenames {
		stats.checked++
		if finding := c.uncss_filename_finding(c.unnames_file_path(abs_path), c.es_tree_position(t, t.root),
			o, ignore)
		{
			findings << finding
		}
	}
	if o.check_properties {
		for node in 0 .. t.nodes.len {
			if t.typ(node) != .identifier || !unnames_should_report_as_property(t, node) {
				continue
			}
			stats.checked++
			name := unnames_name(t, node)
			if name == '__proto__' {
				continue
			}
			replacements := c.unnr_name_replacements(name, o, ignore)
			if replacements.total == 0 {
				continue
			}
			finding := unnr_finding(c.es_tree_position(t, node), name, replacements, 'property')
			mut suggestions := []Suggestion{}
			if replacements.total > 1 && !un_is_type(t, unnames_parent(t, node), .export_specifier) {
				for replacement in replacements.samples {
					if unnames_is_identifier_name(replacement) {
						suggestions << Suggestion{
							message_id: 'rename'
							data:       {
								'replacement': replacement
							}
							fix:        fix_replace_range(t.nodes[node].start, t.nodes[node].end, replacement)
						}
					}
				}
			}
			findings << Finding{
				...finding
				suggestions: suggestions
			}
		}
	}
	if o.check_variables {
		tree := c.scope_tree(root)
		tokens := c.un_tokens(t)
		mut tracker := UnnamesTracker{}
		for variable in unnames_all_variables(tree, 0) {
			stats.checked++
			if finding := c.unnr_variable_problem(t, tokens, tree, variable, o, ignore, mut tracker) {
				findings << finding
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unnr_variable_problem ports reportVariable.
fn (mut c Checker) unnr_variable_problem(t &estree.EsTree, tokens &SourceTokens, tree &ScopeTree, variable UnnamesVariable, o &UnnrOptions, ignore []UncRegexp, mut tracker UnnamesTracker) ?Finding {
	definition := tree.variables[variable.index].defs[0]
	// The member of an enum is a property of its object: a use of it is no reference.
	if definition.kind == .ts_enum_member {
		return none
	}
	mut replacements := c.unnr_name_replacements(tree.variables[variable.index].name, o, ignore)
	if replacements.total == 0 {
		return none
	}
	name := c.un_reference_node(t, definition.name)?
	if !unnames_should_check_import(t, name, o.default_and_namespace, o.shorthand_imports) {
		return none
	}
	if !o.check_shorthand_properties && un_is_shorthand_property_value(t, name) {
		return none
	}
	scopes := unnames_reference_scopes(tree, variable)
	mut samples := []string{}
	for sample in replacements.samples {
		samples << unnames_available_name(tree, sample, scopes, tracker) or { continue }
	}
	if samples.len == 0 {
		return none
	}
	replacements.samples = samples
	finding := unnr_finding(c.es_tree_position(t, name), t.string_of(name, .name) or { 'undefined' },
		replacements, 'variable')
	identifiers := c.unnames_identifiers(t, tree, variable)
	if !unnames_should_rename(t, identifiers)
		|| !c.unnr_should_fix_parameter(t, tokens, definition.kind == .parameter, name)
		|| unnames_is_used_in_vue_template(tree, variable) {
		return finding
	}
	if replacements.total == 1 {
		tracker.add(samples[0], scopes)
		has_fix, fix := c.merge_fixes(c.unnames_rename(t, identifiers, samples[0])) or {
			return finding
		}
		return Finding{
			...finding
			has_fix: has_fix
			fix:     fix
		}
	}
	mut suggestions := []Suggestion{}
	for sample in samples {
		if !unnames_is_identifier_name(sample) {
			continue
		}
		has_fix, fix := c.merge_fixes(c.unnames_rename(t, identifiers, sample)) or { continue }
		if has_fix {
			suggestions << Suggestion{
				message_id: 'rename'
				data:       {
					'replacement': sample
				}
				fix:        fix
			}
		}
	}
	return Finding{
		...finding
		suggestions: suggestions
	}
}

// uncss_filename_finding is the report on the name of a file.
fn (mut c Checker) uncss_filename_finding(path string, position Ident, o &UnnrOptions, ignore []UncRegexp) ?Finding {
	filename := importx.basename(path)
	extension := importx.extname(filename)
	mut replacements := c.unnr_name_replacements(filename[..filename.len - extension.len], o, ignore)
	if replacements.total == 0 {
		return none
	}
	replacements.samples = replacements.samples.map(it + extension)
	return unnr_finding(position, filename, replacements, 'filename')
}

// uncss_name_replacements is the rule on a .css file.
fn (mut f CssFile) uncss_name_replacements() ! {
	mut c := f.checker
	cached := c.unnr_cached_options(f.options)!
	o := cached.options
	ignore := cached.ignore
	if o.check_filenames {
		if finding := c.uncss_filename_finding(f.path, Ident{}, o, ignore) {
			f.uncss_on_root()
			f.report_node(f.root, finding)
		}
	}
	if !o.check_variables {
		return
	}
	for name in f.uncss_names() {
		replacements := c.unnr_name_replacements(name.name, o, ignore)
		if replacements.total > 0 {
			f.at(name.step, name.selector)
			f.uncss_report_indexes(name.start, name.end, unnr_finding(Ident{}, name.name, replacements,
				'identifier'))
		}
	}
}
