module rules

import browserslist
import json2
import os
import time

// Port of the `unicorn/no-unnecessary-polyfills` rule of eslint-plugin-unicorn 81.0.2, with what it
// takes of core-js-compat 3.52.0 (unicorn_no_unnecessary_polyfills_data.v) and browserslist 4.30.0
// (the module browserslist).

const unnup_messages = {
	'unnecessaryPolyfill':     'Use built-in instead.'
	'unnecessaryCoreJsModule': 'All polyfilled features imported from `{{coreJsModule}}` are available as built-ins. Use the built-ins instead.'
}

const unnup_additional_modules = {
	'es.promise.finally':         'p-finally'
	'es.object.set-prototype-of': 'setprototypeof'
	'es.string.code-point-at':    'code-point-at'
}

const unnup_direct_checks = ['es6-symbol', 'promise-polyfill', 'es6-promise', 'weakmap-polyfill']

// unnup_aliases are the names core-js-compat gives the engines of browserslist, and its own aliases.
const unnup_aliases = {
	'and_chr':      'chrome-android'
	'and_ff':       'firefox-android'
	'ie_mob':       'ie'
	'ios_saf':      'ios'
	'oculus':       'quest'
	'op_mob':       'opera-android'
	'opera_mobile': 'opera-android'
	'react':        'react-native'
	'reactnative':  'react-native'
	'ya_android':   'yandex-android'
}

// unnup_newest is the version of the ones without a number (`latest`, Safari TP).
const unnup_newest = '999999999'

// UnnupTargets are the features the targets of a file lack: none when it has no targets, or they are
// not valid.
struct UnnupTargets {
	known       bool
	unavailable map[string]bool
}

struct UnnupEngine {
	name    string
	version string
}

// UnnupData is what the rule has read, for the whole run.
@[heap]
struct UnnupData {
mut:
	db       &browserslist.Database = unsafe { nil }
	features []string
	versions map[string][]string // of the engines that have each feature, `-` for none
	entries  map[string]int      // the line of unnup_lists of each entry of core-js
	lists    []string
	// The features by the words a module with their polyfill can start with, the words by their first
	// character, and the ones after `es`.
	by_token     map[string][]int
	tokens       map[string][]string
	constructors []string
	polyfills    map[string]int // the feature of each module asked, -1 for none
	targets      map[string]UnnupTargets
}

fn unnup_check_options(options []json2.Any) !bool {
	if options.len > 0 && options[0] !is map[string]json2.Any {
		return error('expected an object')
	}
	return true
}

fn (mut c Checker) lint_unicorn_no_unnecessary_polyfills(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	options := c.rule_options(unicorn_no_unnecessary_polyfills)
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		if t.typ(node) !in [.literal, .template_literal] {
			continue
		}
		parent := t.nodes[node].parent
		if parent < 0 {
			continue
		}
		is_source := t.typ(parent) in [.import_declaration, .import_expression]
			&& unpromises_child(t, parent, .source) == node
		if !is_source
			&& !(un_is_call(t, parent, names: ['require'], arguments_length: 1, optional: false)
				&& unpromises_list(t, parent, .arguments)[0] == node) {
			continue
		}
		stats.checked++
		imported := un_static_string_value(t, node) or { continue }
		if imported != '' && imported[0] in [`.`, `/`] {
			continue
		}
		if c.unnup == unsafe { nil } {
			c.unnup = unnup_new_data()
		}
		message := c.unnup.message_of(imported, os.dir(abs_path), options)!
		if message == '' {
			continue
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: message
			data:       if message == 'unnecessaryCoreJsModule' {
				{
					'coreJsModule': imported
				}
			} else {
				map[string]string{}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unnup_new_data reads the features and what polyfills of them are called.
fn unnup_new_data() &UnnupData {
	mut d := &UnnupData{
		lists: unnup_lists.split('\n')
	}
	rows := unnup_versions.split('\n').map(it.split(' '))
	for line in unnup_features.split('\n') {
		id := line.all_before(' ')
		d.features << id
		if !line.contains(' ') {
			continue
		}
		d.versions[id] = rows[line.all_after(' ').int()]
		index := d.features.len - 1
		parts := id.split('.')
		mut tokens := []string{}
		if parts[0] == 'es' {
			tokens << 'es'
			for name in [parts[1].to_lower_ascii(), unnup_camel_case(parts[1]).to_lower_ascii()] {
				if name !in d.constructors {
					d.constructors << name
				}
			}
		} else {
			unnup_add_tokens(mut tokens, parts[0])
		}
		unnup_add_tokens(mut tokens, parts[1])
		unnup_add_tokens(mut tokens, if parts.len > 2 { parts[2] } else { '' })
		unnup_add_tokens(mut tokens, unnup_additional_modules[id] or { '' })
		for token in tokens {
			if token !in d.by_token {
				d.tokens[token[..1]] << token
			}
			d.by_token[token] << index
		}
	}
	return d
}

// unnup_camel_case ports camelCase of change-case for a name of core-js: lower case words between
// hyphens (tools/gen_browserslist_data.mjs checks that it does).
fn unnup_camel_case(name string) string {
	words := name.split('-')
	return words[0] + words[1..].map(it.capitalize()).join('')
}

// unnup_first_segment ports getFirstSegment.
fn unnup_first_segment(value string) string {
	at := value.index_any('-./')
	return if at < 0 { value } else { value[..at] }
}

// unnup_add_tokens ports addPolyfillToken.
fn unnup_add_tokens(mut tokens []string, value string) {
	if value == '' {
		return
	}
	lower := value.to_lower_ascii()
	camel := unnup_camel_case(value).to_lower_ascii()
	for token in [lower, unnup_first_segment(lower), camel, unnup_first_segment(camel)] {
		if token !in tokens {
			tokens << token
		}
	}
}

// message_of is the message about a module, '' for none.
fn (mut d UnnupData) message_of(imported string, directory string, options []json2.Any) !string {
	entry := imported.replace_once('core-js-pure', 'core-js').trim_string_right('.js')
	if entry.starts_with('core-js') {
		if features := d.entry(entry) {
			if !d.targets_of(directory, options).have(features) {
				return ''
			}
			return if features.len > 1 { 'unnecessaryCoreJsModule' } else { 'unnecessaryPolyfill' }
		}
	}
	index := d.polyfill_of(imported)
	if index < 0 {
		return ''
	}
	id := d.features[index]
	if vue_js_to_lower(imported) in unnup_direct_checks {
		targets := d.targets_of(directory, options)
		return if targets.known && id !in targets.unavailable { 'unnecessaryPolyfill' } else { '' }
	}
	parts := id.split('.')
	features := d.entry('core-js/full/' + parts[1] + if parts.len > 2 { '/' + parts[2] } else { '' }) or {
		return ''
	}
	return if d.targets_of(directory, options).have(features) { 'unnecessaryPolyfill' } else { '' }
}

// entry are the features of an entry of core-js.
fn (mut d UnnupData) entry(name string) ?[]string {
	if d.entries.len == 0 {
		mut last := ''
		for line in unnup_entries.split('\n') {
			shared := int(line[0])
			length := if shared <= `9` {
				shared - `0`
			} else if shared >= `a` {
				shared - `a` + 10
			} else {
				shared - `A` + 36
			}
			last = last[..length] + line[1..].all_before(' ')
			d.entries[last] = line.all_after(' ').int()
		}
	}
	list := d.entries[name] or { return none }
	mut out := []string{}
	for run in d.lists[list].split(',') {
		first := run.all_before('-').int()
		for index in first .. run.all_after('-').int() + 1 {
			out << d.features[index]
		}
	}
	return out
}

// have ports areFeaturesAvailable: a proposal is not there while the feature it became is not.
fn (targets &UnnupTargets) have(features []string) bool {
	return targets.known && features.all(it !in targets.unavailable
		&& !(it.starts_with('esnext.') && it.replace_once('esnext.', 'es.') in targets.unavailable))
}

// --- The polyfills -----------------------------------------------------------------------------

// polyfill_of is the index of the feature a module has the polyfill of, -1 for none
// (getBestMatchingPolyfill of getPolyfillCandidates): the one with the shortest name, the first of
// them.
fn (mut d UnnupData) polyfill_of(imported string) int {
	if known := d.polyfills[imported] {
		return known
	}
	mut best := -1
	mut segments := 0
	folded := unnup_fold(imported)
	for index in d.candidates(vue_js_to_lower(imported)) {
		count := d.features[index].count('.') + 1
		if best >= 0 && count >= segments {
			continue
		}
		if unnup_is_polyfill_of(folded, d.features[index]) {
			best = index
			segments = count
		}
	}
	d.polyfills[imported] = best
	return best
}

// unnup_delimiters are what can be between two words of a module, or nothing.
const unnup_delimiters = ['', '.', '-', '.prototype.', '/']

const unnup_prefixes = ['mdn-polyfills/', 'polyfill-']

// unnup_is_polyfill_of tells whether a module has the polyfill of a feature, as its regular expression
// does: `text` is the module with its case folded.
fn unnup_is_polyfill_of(text string, id string) bool {
	if additional := unnup_additional_modules[id] {
		if text == additional {
			return true
		}
	}
	parts := id.split('.')
	constructor := unnup_spellings(parts[1])
	prefixed := unnup_after(text, [0], unnup_prefixes)
	mut starts := [0]
	starts << prefixed
	mut version := unnup_after(text, starts, [parts[0]])
	if parts[0] == 'es' {
		// es, es6, es2015…
		for i := 0; i < version.len; i++ {
			if version[i] < text.len && text[version[i]].is_digit() {
				version << version[i] + 1
			}
		}
	}
	mut ends := unnup_after(text, unnup_after(text, version, unnup_delimiters), constructor)
	mut target := constructor.clone()
	if parts.len > 2 {
		target = unnup_spellings(parts[2])
		mut constructors := ends.clone()
		constructors << unnup_after(text, starts, constructor)
		ends << unnup_after(text, unnup_after(text, constructors, unnup_delimiters), target)
	}
	return text.len in unnup_after(text, ends, ['', '-polyfill'])
		|| text.len in unnup_after(text, prefixed, target)
		|| text.len in unnup_after(text, unnup_after(text, [0], target), ['-polyfill'])
}

// unnup_spellings are the two ways to write a name of core-js, in lower case.
fn unnup_spellings(name string) []string {
	return [name.to_lower_ascii(), unnup_camel_case(name).to_lower_ascii()]
}

// unnup_after is where a text goes on after one of the words at one of the positions.
fn unnup_after(text string, positions []int, words []string) []int {
	mut out := []int{}
	for at in positions {
		for word in words {
			if text[at..].starts_with(word) && at + word.len !in out {
				out << at + word.len
			}
		}
	}
	return out
}

// unnup_fold is the simple case folding of the characters that are the same as an ASCII one for a
// regular expression with `iv`: the long s and the sign of the kelvin too.
fn unnup_fold(text string) string {
	return text.to_lower_ascii().replace_each(['\u017f', 's', '\u212a', 'k'])
}

// is_potential_es_prefix ports isPotentialEsPrefix.
fn (d &UnnupData) is_potential_es_prefix(imported string) bool {
	if !imported.starts_with('es') {
		return false
	}
	mut at := 2
	for at < imported.len && imported[at] >= `0` && imported[at] <= `9` {
		at++
	}
	if imported[at..].starts_with('.prototype.') {
		at += '.prototype.'.len
	} else if at < imported.len && imported[at] in [`.`, `-`, `/`] {
		at++
	}
	rest := imported[at..]
	return d.constructors.any(rest.starts_with(it))
}

// candidates ports getPolyfillCandidates, as indexes of features.
fn (d &UnnupData) candidates(imported string) []int {
	name := imported.trim_string_left(if imported.starts_with('polyfill-') {
		'polyfill-'
	} else {
		'mdn-polyfills/'
	})
	if name == '' {
		return []
	}
	tokens := d.tokens[name[..1]] or { return [] }
	segment := unnup_first_segment(name)
	is_es := d.is_potential_es_prefix(name)
	mut seen := map[int]bool{}
	for token in tokens {
		if token == 'es' {
			if segment != name || !is_es {
				continue
			}
		} else if !segment.starts_with(token) {
			continue
		}
		for index in d.by_token[token] {
			seen[index] = true
		}
	}
	if is_es {
		for index in d.by_token['es'] {
			seen[index] = true
		}
	}
	return seen.keys()
}

// --- The targets -------------------------------------------------------------------------------

// targets_of are the ones of the options, or of the configuration of browserslist or the `engines` of
// the package a directory is in.
fn (mut d UnnupData) targets_of(directory string, options []json2.Any) UnnupTargets {
	mut option := json2.Any(json2.null)
	if options.len > 0 {
		option = options[0].as_map()['targets'] or { option }
	}
	key := directory + '\n' + js_json_stringify(option)
	if known := d.targets[key] {
		return known
	}
	// Any error is no targets, as for the rule.
	targets := d.read_targets(directory, option) or { UnnupTargets{} }
	d.targets[key] = targets
	return targets
}

fn (mut d UnnupData) read_targets(directory string, option json2.Any) !UnnupTargets {
	if d.db == unsafe { nil } {
		d.db = browserslist.open()
	}
	mut targets := option
	if pf_truthy(option) {
		if unnup_is_query(targets) {
			return d.targets_of_versions(d.db.browserslist(unnup_queries(targets)!,
				path: directory
				env:  'production'
			)!)
		}
	} else {
		config := d.db.load_config(path: directory, env: 'production')!
		if config.found {
			return d.targets_of_versions(d.db.browserslist(config.queries,
				path: directory
				env:  'production'
			)!)
		}
		package := unc_read_package_json(directory) or { return UnnupTargets{} }
		targets = package.fields['engines'] or { return UnnupTargets{} }
		if !pf_truthy(targets) {
			return UnnupTargets{}
		}
		if targets is []json2.Any {
			return d.targets_of_versions(targets.map(js_string_of_json(it)))
		}
	}
	return unnup_compat(d.engines_of(targets)!, d.features, d.versions)
}

// targets_of_versions are the ones of what browserslist selects: the last version of each browser, which
// is the oldest one.
fn (mut d UnnupData) targets_of_versions(versions []string) !UnnupTargets {
	mut browsers := map[string]string{}
	for version in versions {
		parts := version.split(' ')
		browsers[parts[0]] = if parts.len > 1 { parts[1] } else { 'undefined' }
	}
	mut engines := []UnnupEngine{}
	for name, version in browsers {
		engines << UnnupEngine{name.to_lower_ascii(), version}
	}
	return unnup_compat(unnup_normalize(engines, false)!, d.features, d.versions)
}

// unnup_is_query tells whether a value is a query or an array of them.
fn unnup_is_query(value json2.Any) bool {
	return json_kind(value) in [.string, .array]
}

fn unnup_queries(value json2.Any) ![]string {
	if value is []json2.Any {
		if value.any(json_kind(it) != .string) {
			return error('the queries are not strings')
		}
		return value.map(it.str())
	}
	return [value.str()]
}

// engines_of ports targetsParser: the oldest version of each engine.
fn (mut d UnnupData) engines_of(value json2.Any) !map[string]string {
	mut targets := map[string]json2.Any{}
	if value is map[string]json2.Any {
		for key in js_object_keys(value) {
			targets[key.to_lower_ascii()] = value[key] or { continue }
		}
	} else {
		targets['browsers'] = value
	}
	browsers := targets['browsers'] or { json2.Any(json2.null) }
	modules := targets['esmodules'] or { json2.Any(json2.null) }
	node := targets['node'] or { json2.Any(json2.null) }
	intersect := modules is string && modules.str() == 'intersect'
	only_modules := !intersect && pf_truthy(modules)
	mut engines := []UnnupEngine{}
	for name, version in targets {
		if name !in ['browsers', 'esmodules', 'node'] {
			engines << UnnupEngine{name, js_string_of_json(version)}
		}
	}
	if pf_truthy(browsers) && !only_modules {
		if unnup_is_query(browsers) {
			for version in d.db.browserslist(unnup_queries(browsers)!, mobile_to_desktop: true)! {
				parts := version.split(' ')
				engines << UnnupEngine{parts[0], parts[1]}
			}
		} else if browsers is map[string]json2.Any {
			mut lower := map[string]string{}
			for key in js_object_keys(browsers) {
				lower[key.to_lower_ascii()] = js_string_of_json(browsers[key] or { continue })
			}
			for name, version in lower {
				engines << UnnupEngine{name, version}
			}
		}
	}
	if only_modules {
		for index, name in unnup_engines.split(' ') {
			version := unnup_modules.split(' ')[index]
			if version != '-' {
				engines << UnnupEngine{name, version}
			}
		}
	}
	if pf_truthy(node) || (json_kind(node) == .number && json_number(node) == 0) {
		version := js_string_of_json(node)
		engines << UnnupEngine{'node', if node is string && version == 'current' {
			d.db.node_version()!
		} else {
			version
		}}
	}
	return unnup_normalize(engines, intersect)!
}

fn unnup_normalize(engines []UnnupEngine, intersect bool) !map[string]string {
	valid := unnup_engines.split(' ')
	mut oldest := map[string]string{}
	mut names_ := []UnnupEngine{}
	for engine in engines {
		mut name := browserslist.aliases[engine.name] or { engine.name }
		name = unnup_aliases[name] or { name }
		if name in valid {
			names_ << UnnupEngine{name, engine.version}
		}
	}
	for engine in names_ {
		version := if engine.version.to_lower_ascii() in ['latest', 'tp'] {
			unnup_newest
		} else {
			engine.version
		}
		if !version.contains_any('0123456789') {
			return error('Invalid version "${version}" for "${engine.name}"')
		}
		if known := oldest[engine.name] {
			if unnup_compare(version, known) > 0 {
				continue
			}
		}
		oldest[engine.name] = version
	}
	if intersect {
		for index, name in valid {
			version := unnup_modules.split(' ')[index]
			if version == '-' {
				oldest.delete(name)
			} else if known := oldest[name] {
				if unnup_compare(version, known) > 0 {
					oldest[name] = version
				}
			}
		}
	}
	return oldest
}

// unnup_version are the numbers of a version (SemVer): the first ones of the text.
fn unnup_version(text string) []f64 {
	mut out := []f64{cap: 3}
	mut at := text.index_any('0123456789')
	for at >= 0 && at < text.len && text[at].is_digit() && out.len < 3 {
		mut value := f64(0)
		for at < text.len && text[at].is_digit() {
			value = value * 10 + f64(text[at] - `0`)
			at++
		}
		out << value
		if at >= text.len || text[at] != `.` {
			break
		}
		at++
	}
	for out.len < 3 {
		out << 0
	}
	return out
}

fn unnup_compare(a string, b string) int {
	left := unnup_version(a)
	right := unnup_version(b)
	for i in 0 .. 3 {
		if left[i] != right[i] {
			return if left[i] < right[i] { -1 } else { 1 }
		}
	}
	return 0
}

// unnup_compat ports core-js-compat's compat: the features that some engine lacks, or all of them
// without engines. The proposals that are features now are not listed.
fn unnup_compat(engines map[string]string, features []string, versions map[string][]string) UnnupTargets {
	columns := unnup_engines.split(' ')
	mut unavailable := map[string]bool{}
	for id in features {
		if id !in versions || (id.starts_with('esnext.') && id.replace_once('esnext.', 'es.') in versions) {
			continue
		}
		if engines.len == 0 {
			unavailable[id] = true
			continue
		}
		row := versions[id]
		for name, version in engines {
			since := row[columns.index(name)]
			if since == '-' || unnup_compare(version, since) < 0 {
				unavailable[id] = true
				break
			}
		}
	}
	return UnnupTargets{
		known:       true
		unavailable: unavailable
	}
}
