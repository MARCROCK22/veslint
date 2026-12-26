module rules

import estree
import json2
import time

// Port of the `unicorn/consistent-compound-words` rule of eslint-plugin-unicorn 81.0.2, with its options
// and its suggestions.

const unccw_messages = {
	'consistent-compound-words/error':  'Prefer `{{replacement}}` over `{{name}}`.'
	'consistent-compound-words/rename': 'Rename to `{{replacement}}`.'
}

const unccw_default_replacements = {
	'backGround':   'background'
	'callBack':     'callback'
	'checkBox':     'checkbox'
	'clipBoard':    'clipboard'
	'codeBase':     'codebase'
	'dataBase':     'database'
	'downLoad':     'download'
	'feedBack':     'feedback'
	'foreGround':   'foreground'
	'frameWork':    'framework'
	'headLine':     'headline'
	'keyBoard':     'keyboard'
	'keyFrame':     'keyframe'
	'lifeCycle':    'lifecycle'
	'metaData':     'metadata'
	'midPoint':     'midpoint'
	'nameSpace':    'namespace'
	'overRide':     'override'
	'passWord':     'password'
	'payLoad':      'payload'
	'placeHolder':  'placeholder'
	'preView':      'preview'
	'screenShot':   'screenshot'
	'sideBar':      'sidebar'
	'subClass':     'subclass'
	'subDirectory': 'subdirectory'
	'subDomain':    'subdomain'
	'subMenu':      'submenu'
	'subProcess':   'subprocess'
	'subString':    'substring'
	'subTree':      'subtree'
	'subType':      'subtype'
	'subTitle':     'subtitle'
	'timeOut':      'timeout'
	'timeStamp':    'timestamp'
	'toolBar':      'toolbar'
	'toolKit':      'toolkit'
	'toolTip':      'tooltip'
	'touchScreen':  'touchscreen'
	'unSubscribe':  'unsubscribe'
	'underScore':   'underscore'
	'upLoad':       'upload'
	'userName':     'username'
	'viewPort':     'viewport'
	'webCam':       'webcam'
	'webHook':      'webhook'
	'webSite':      'website'
	'weekEnd':      'weekend'
	'whiteSpace':   'whitespace'
	'wildCard':     'wildcard'
	'workFlow':     'workflow'
	'workSpace':    'workspace'
}

struct UnccwOptions {
	check_properties           bool
	check_variables            bool = true
	default_and_namespace      UnnamesCheckImports
	shorthand_imports          UnnamesCheckImports
	check_shorthand_properties bool
	replacements               map[string]string
	allow_list                 map[string]json2.Any
	// The discouraged names, the longest first, and the same with the first letter in upper case.
	discouraged       []string
	discouraged_upper []string
	// upper_starts are the bytes one of discouraged_upper starts with.
	upper_starts [256]bool
	// What the rule asks of the parts of a name of a style sheet: the discouraged names with their
	// words apart (`call-back`, `call_back`), in order, and their replacements.
	separated      map[string]string
	separated_keys []string
}

fn unccw_options(options []json2.Any) !UnccwOptions {
	o := option_object(unicorn_consistent_compound_words, options, ['checkProperties', 'checkVariables',
		'checkDefaultAndNamespaceImports', 'checkShorthandImports', 'checkShorthandProperties',
		'extendDefaultReplacements', 'replacements', 'allowList'])!
	mut replacements := if unnames_bool(o, 'extendDefaultReplacements', true)! {
		unccw_default_replacements.clone()
	} else {
		map[string]string{}
	}
	for name, replacement in unnames_object(o, 'replacements')! {
		if replacement is string && replacement != '' && name != '' {
			replacements[name] = replacement
		} else if replacement is bool && !replacement && name != '' {
			replacements.delete(name)
		} else {
			return error('option `replacements` of `${unicorn_consistent_compound_words}` must map names to a text or false')
		}
	}
	mut discouraged := replacements.keys()
	discouraged.sort_with_compare(fn (a &string, b &string) int {
		return utf16_units(*b).len - utf16_units(*a).len
	})
	discouraged_upper := discouraged.map(unnames_upper_first(it))
	mut upper_starts := [256]bool{}
	for name in discouraged_upper {
		upper_starts[name[0]] = true
	}
	mut separated := map[string]string{}
	for separator in [u8(`-`), `_`] {
		for name in discouraged {
			separated[uncss_separated(name, separator)] = replacements[name]
		}
	}
	return UnccwOptions{
		check_properties:           o.bool_value('checkProperties')!
		check_variables:            unnames_bool(o, 'checkVariables', true)!
		default_and_namespace:      unnames_check_imports(o, 'checkDefaultAndNamespaceImports')!
		shorthand_imports:          unnames_check_imports(o, 'checkShorthandImports')!
		check_shorthand_properties: o.bool_value('checkShorthandProperties')!
		replacements:               replacements
		allow_list:                 unnames_object(o, 'allowList')!
		discouraged:                discouraged
		discouraged_upper:          discouraged_upper
		upper_starts:               upper_starts
		separated:                  separated
		separated_keys:             separated.keys()
	}
}

// UnccwCachedOptions are the options of the rule for the options it was written with.
struct UnccwCachedOptions {
	written []json2.Any
	options &UnccwOptions
}

// unccw_cached_options is unccw_options, read once for each set of options: the files of a project
// share them, and the lists take longer to make than most files to lint.
fn (mut c Checker) unccw_cached_options(options []json2.Any) !&UnccwOptions {
	for cached in c.unccw_options_cache {
		if same_options(cached.written, options) {
			return cached.options
		}
	}
	read := unccw_options(options)!
	c.unccw_options_cache << UnccwCachedOptions{
		written: options
		options: &read
	}
	return &read
}

// unccw_is_boundary ports the lookahead `(?=$|[\d_$]|\p{Uppercase_Letter})` at the offset of a name.
fn (mut c Checker) unccw_is_boundary(name string, offset int) bool {
	if offset == name.len {
		return true
	}
	ch := name[offset]
	if ch >= 0x80 {
		return c.unnames_matches(r'^\p{Lu}', name[offset..])
	}
	return ch.is_digit() || ch == `_` || ch == `$` || (ch >= `A` && ch <= `Z`)
}

// unccw_match is the length of the match of the regular expression of buildReplacementRegExp at the
// offset of a name, 0 for none: a discouraged name at its start, or with the first letter in upper case
// anywhere.
fn (mut c Checker) unccw_match(name string, offset int, o &UnccwOptions) int {
	rest := name[offset..]
	if offset == 0 {
		for discouraged in o.discouraged {
			if rest.starts_with(discouraged) && c.unccw_is_boundary(name, discouraged.len) {
				return discouraged.len
			}
		}
	}
	if !o.upper_starts[name[offset]] {
		return 0
	}
	for discouraged in o.discouraged_upper {
		if rest.starts_with(discouraged) && c.unccw_is_boundary(name, offset + discouraged.len) {
			return discouraged.len
		}
	}
	return 0
}

// unccw_part ports getReplacementForPart.
fn (o &UnccwOptions) unccw_part(part string) string {
	replacement := o.replacements[part] or {
		o.replacements[unnames_lower_first(part)] or { return part }
	}
	return if unnames_is_upper_first(part) {
		unnames_upper_first(replacement)
	} else {
		unnames_lower_first(replacement)
	}
}

// unccw_replacement ports getNameReplacement: the name with its compound words as they should be, none
// when they are.
fn (mut c Checker) unccw_replacement(name string, o &UnccwOptions) ?string {
	if o.discouraged.len == 0 || name in o.allow_list || unnames_is_upper_case(name) {
		return none
	}
	mut out := ''
	mut last := 0
	mut at := 0
	for at < name.len {
		length := c.unccw_match(name, at, o)
		if length == 0 {
			at += utf8_char_len(name[at])
			continue
		}
		out += name[last..at] + o.unccw_part(name[at..at + length])
		at += length
		last = at
	}
	out += name[last..]
	if out == name {
		return none
	}
	return out
}

fn (mut c Checker) lint_unicorn_consistent_compound_words(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	o := c.unccw_cached_options(c.rule_options(unicorn_consistent_compound_words))!
	t := c.es_tree(root, abs_path) or { return findings }
	if o.check_properties {
		for node in 0 .. t.nodes.len {
			if t.typ(node) !in [.identifier, .private_identifier] {
				continue
			}
			stats.checked++
			if finding := c.unccw_property_problem(t, node, o) {
				findings << finding
			}
		}
	}
	if o.check_variables {
		tree := c.scope_tree(root)
		mut tracker := UnnamesTracker{}
		for variable in unnames_all_variables(tree, 0) {
			stats.checked++
			if finding := c.unccw_variable_problem(t, tree, variable, o, mut tracker) {
				findings << finding
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unccw_property_problem ports reportProperty.
fn (mut c Checker) unccw_property_problem(t &estree.EsTree, node int, o &UnccwOptions) ?Finding {
	name := unnames_name(t, node)
	if name == '__proto__' {
		return none
	}
	replacement := c.unccw_replacement(name, o)?
	if un_is_type(t, unnames_parent(t, node), .export_specifier) {
		return none
	}
	// When variables are checked, a parameter property is reported as a variable.
	if !(!o.check_variables && unnames_is_ts_parameter_property_name(t, node))
		&& !unnames_should_report_as_property(t, node) {
		return none
	}
	return Finding{
		stmt:       c.es_tree_position(t, node)
		message_id: 'consistent-compound-words/error'
		data:       {
			'name':        name
			'replacement': replacement
		}
	}
}

// unccw_variable_problem ports reportVariable.
fn (mut c Checker) unccw_variable_problem(t &estree.EsTree, tree &ScopeTree, variable UnnamesVariable, o &UnccwOptions, mut tracker UnnamesTracker) ?Finding {
	replacement := c.unccw_replacement(tree.variables[variable.index].name, o)?
	name := c.un_reference_node(t, tree.variables[variable.index].defs[0].name)?
	if !unnames_should_check_import(t, name, o.default_and_namespace, o.shorthand_imports) {
		return none
	}
	if !o.check_shorthand_properties && un_is_shorthand_property_value(t, name) {
		return none
	}
	scopes := unnames_reference_scopes(tree, variable)
	safe := if unnames_is_identifier_name(replacement) {
		unnames_available_name(tree, replacement, scopes, tracker) or { '' }
	} else {
		''
	}
	mut finding := Finding{
		stmt:       c.es_tree_position(t, name)
		message_id: 'consistent-compound-words/error'
		data:       {
			// The name of an enum member written as a string is no Identifier.
			'name':        t.string_of(name, .name) or { 'undefined' }
			'replacement': if safe == '' { replacement } else { safe }
		}
	}
	identifiers := c.unnames_identifiers(t, tree, variable)
	if safe != '' && unnames_should_rename(t, identifiers)
		&& !unnames_is_used_in_vue_template(tree, variable) {
		tracker.add(safe, scopes)
		has_fix, fix := c.merge_fixes(c.unnames_rename(t, identifiers, safe)) or { return finding }
		if has_fix {
			finding = Finding{
				...finding
				suggestions: [
					Suggestion{
						message_id: 'consistent-compound-words/rename'
						data:       {
							'replacement': safe
						}
						fix:        fix
					},
				]
			}
		}
	}
	return finding
}

// uncss_separated is a discouraged name with a separator between its words: `webSite`, `web-site`.
fn uncss_separated(name string, separator u8) string {
	mut out := []u8{cap: name.len + 4}
	mut i := 0
	for i < name.len {
		out << name[i]
		if name[i] >= `a` && name[i] <= `z` && i + 1 < name.len && name[i + 1] >= `A`
			&& name[i + 1] <= `Z` {
			out << separator
			out << name[i + 1] + 32
			i++
		}
		i++
	}
	return out.bytestr()
}

// uncss_consistent_compound_words is the rule on a .css file.
fn (mut f CssFile) uncss_consistent_compound_words() ! {
	mut c := f.checker
	o := c.unccw_cached_options(f.options)!
	if !o.check_variables || o.discouraged.len == 0 {
		return
	}
	// getNonJavaScriptNameReplacer: the names with their words apart, and then each part of the name.
	segment_options := UnccwOptions{
		...o
		allow_list: map[string]json2.Any{}
	}
	for name in f.uncss_names() {
		if name.name in o.allow_list {
			continue
		}
		mut whole := ''
		mut at := 0
		for at < name.name.len {
			mut found := ''
			if at == 0 || name.name[at - 1] in [`-`, `_`] {
				rest := name.name[at..]
				for key in o.separated_keys {
					if rest.starts_with(key) && (rest.len == key.len || rest[key.len] in [
						`-`,
						`_`,
					]) {
						found = key
						break
					}
				}
			}
			if found != '' {
				whole += o.separated[found]
				at += found.len
			} else {
				whole += name.name[at..at + 1]
				at++
			}
		}
		mut replacement := ''
		mut start := 0
		for i in 0 .. whole.len + 1 {
			if i < whole.len && whole[i] !in [`-`, `_`] {
				continue
			}
			part := whole[start..i]
			replacement += if part == '' {
				''
			} else {
				c.unccw_replacement(part, segment_options) or { part }
			}
			if i < whole.len {
				replacement += whole[i..i + 1]
			}
			start = i + 1
		}
		if replacement == name.name {
			continue
		}
		f.at(name.step, name.selector)
		f.uncss_report_indexes(name.start, name.end, Finding{
			message_id: 'consistent-compound-words/error'
			data:       {
				'name':        name.name
				'replacement': replacement
			}
		})
	}
}
