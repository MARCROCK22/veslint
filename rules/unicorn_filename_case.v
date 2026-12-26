module rules

import css { Place }
import importx
import json2
import os
import time

// Port of the `unicorn/filename-case` rule of eslint-plugin-unicorn 81.0.2, with its options.

const unfnc_messages = {
	'filename-case':      'Filename is not in {{chosenCases}}. Rename it to {{renamedFilenames}}.'
	'directory-case':     'Directory name `{{directory}}` is not in {{chosenCases}}. Rename it to {{renamedDirectories}}.'
	'filename-extension': 'File extension `{{extension}}` is not in lowercase. Rename it to `{{filename}}`.'
}

// The names of files no case is asked of. The original has others (AGENTS.md, Cargo.toml,
// .github/CODEOWNERS…), none of a file veslint lints.
const unfnc_reserved_basenames = ['index.js', 'index.mjs', 'index.cjs', 'index.ts', 'index.tsx',
	'index.vue']

// The directories no case is asked of, relative to the current directory.
const unfnc_reserved_directories = ['.bitbucket', '.forgejo', '.gitea', '.github', '.gitlab',
	'docs/ISSUE_TEMPLATE', 'docs/issue_template', '.github/ISSUE_TEMPLATE', '.github/issue_template',
	'.gitea/ISSUE_TEMPLATE', '.gitea/issue_template', '.forgejo/ISSUE_TEMPLATE',
	'.forgejo/issue_template', 'ISSUE_TEMPLATE', 'issue_template', '.gitlab/ISSUE_TEMPLATE',
	'.gitlab/issue_template', '.gitea/default_merge_message', '.forgejo/default_merge_message',
	'.github/DISCUSSION_TEMPLATE', '.gitlab/issue_templates', '.gitlab/merge_request_templates']

// The same, in any case.
const unfnc_any_case_reserved_directories = ['pull_request_template', 'docs/pull_request_template',
	'.github/pull_request_template', '.azuredevops/pull_request_template', '.vsts/pull_request_template']

const unfnc_case_names = {
	'camelCase':             'camel case'
	'camelCaseWithAcronyms': 'camel case with acronyms'
	'kebabCase':             'kebab case'
	'snakeCase':             'snake case'
	'pascalCase':            'pascal case'
}

const unfnc_option_names = ['ignore', 'multipleFileExtensions', 'checkDirectories', 'directoryRoots']

struct UnfncOptions {
	cases                    []string = ['kebabCase']
	multiple_file_extensions bool     = true
	check_directories        bool     = true
	options                  OptionObject
}

fn unfnc_options(options []json2.Any) !UnfncOptions {
	mut known := unfnc_option_names.clone()
	known << ['case', 'cases']
	o := option_object(unicorn_filename_case, options, known)!
	// validatePatternOption
	for name in ['ignore', 'directoryRoots'] {
		for item in (o.values[name] or { continue }).as_array() {
			if !unc_is_pattern(item) {
				return error(unc_pattern_error(name))
			}
		}
	}
	if 'case' in o.values && 'cases' in o.values {
		return error('`${unicorn_filename_case}` has the option `case` or the option `cases`, not both')
	}
	mut cases := []string{}
	if 'case' in o.values {
		cases << o.string_value('case', unfnc_case_names.keys())!
	}
	for name, chosen in unnames_object(o, 'cases')! {
		if name !in unfnc_case_names || chosen !is bool {
			return error('option `cases` of `${unicorn_filename_case}` must have true or false for one of: ${unfnc_case_names.keys().join(', ')}')
		}
		if chosen.bool() {
			cases << name
		}
	}
	return UnfncOptions{
		cases:                    if cases.len > 0 { cases } else { ['kebabCase'] }
		multiple_file_extensions: unnames_bool(o, 'multipleFileExtensions', true)!
		check_directories:        unnames_bool(o, 'checkDirectories', true)!
		options:                  o
	}
}

// unfnc_is_upper, unfnc_is_lower and unfnc_is_digit: the character at `index`, false past the end.
fn unfnc_is_upper(text string, index int) bool {
	return index < text.len && text[index] >= `A` && text[index] <= `Z`
}

fn unfnc_is_lower(text string, index int) bool {
	return index < text.len && text[index] >= `a` && text[index] <= `z`
}

fn unfnc_is_digit(text string, index int) bool {
	return index < text.len && text[index] >= `0` && text[index] <= `9`
}

// unfnc_is_camel_case_with_acronyms ports isCamelCaseWithAcronyms.
fn unfnc_is_camel_case_with_acronyms(text string) bool {
	if !unfnc_is_lower(text, 0) {
		return false
	}
	mut index := 1
	for index < text.len {
		if unfnc_is_lower(text, index) || unfnc_is_digit(text, index) {
			index++
			continue
		}
		if !unfnc_is_upper(text, index) {
			return false
		}
		start := index
		for unfnc_is_upper(text, index + 1) {
			index++
		}
		if index == start {
			index++
			continue
		}
		if unfnc_is_lower(text, index + 1) {
			// The last capital starts the next word.
			continue
		}
		for unfnc_is_digit(text, index + 1) {
			index++
		}
		if index == text.len - 1 {
			return true
		}
		if !unfnc_is_upper(text, index + 1) {
			return false
		}
		index++
	}
	return true
}

// unfnc_leading_acronym is the length of the match of
// `/^[A-Z]{3,}(?=\d*[A-Z](?:[a-z]|\d+[a-z]))/`, 0 for none.
fn unfnc_leading_acronym(text string) int {
	mut run := 0
	for unfnc_is_upper(text, run) {
		run++
	}
	for length := run; length >= 3; length-- {
		mut at := length
		for unfnc_is_digit(text, at) {
			at++
		}
		if !unfnc_is_upper(text, at) {
			continue
		}
		at++
		for unfnc_is_digit(text, at) {
			at++
		}
		if unfnc_is_lower(text, at) {
			return length
		}
	}
	return 0
}

// unfnc_has_valid_leading_acronym ports hasValidLeadingAcronym.
fn unfnc_has_valid_leading_acronym(text string) bool {
	if text == '' || !text.bytes().all(it.is_alnum()) {
		return false
	}
	length := unfnc_leading_acronym(text)
	if length == 0 {
		return false
	}
	suffix := text[length..]
	return suffix != '' && unnames_change_case(suffix, .pascal) == suffix
}

// unfnc_to_case is the function of the case (`cases[name].fn`).
fn unfnc_to_case(name string, text string) string {
	match name {
		'camelCase' {
			return ucc_camel_case(ucc_camel_case(text))
		}
		'camelCaseWithAcronyms' {
			if unfnc_is_camel_case_with_acronyms(text) {
				return text
			}
			converted := ucc_camel_case(text)
			return if unfnc_is_camel_case_with_acronyms(converted) {
				converted
			} else {
				ucc_camel_case(converted)
			}
		}
		'snakeCase' {
			return unnames_change_case(text, .snake)
		}
		'pascalCase' {
			if unfnc_has_valid_leading_acronym(text) {
				return text
			}
			converted := unnames_change_case(text, .pascal)
			return if unfnc_has_valid_leading_acronym(converted) {
				converted
			} else {
				unnames_change_case(converted, .pascal)
			}
		}
		else {
			return unnames_change_case(text, .kebab)
		}
	}
}

struct UnfncWord {
	ignored bool
mut:
	word string
}

struct UnfncName {
	leading  string
	trailing string
	words    []UnfncWord
}

// unfnc_split_name ports splitName: the underscores around a name, and its parts of characters that
// are and are not of a word.
fn unfnc_split_name(name string) UnfncName {
	rest := name.trim_left('_')
	leading := name[..name.len - rest.len]
	remainder := if leading != '' { rest.trim_right('_') } else { rest }
	mut words := []UnfncWord{}
	for r in remainder.runes() {
		ignored := !(r < 0x80 && (u8(r).is_alnum() || r == `_` || r == `-`))
		if words.len > 0 && words[words.len - 1].ignored == ignored {
			words[words.len - 1].word += r.str()
		} else {
			words << UnfncWord{ignored, r.str()}
		}
	}
	return UnfncName{leading, rest[remainder.len..], words}
}

// is_valid ports isValidName: every word is in one of the cases.
fn (name &UnfncName) is_valid(cases []string) bool {
	for word in name.words {
		if !word.ignored && !cases.any(unfnc_to_case(it, word.word) == word.word) {
			return false
		}
	}
	return true
}

// renamed ports getRenamedNames: the name in each case, each once.
fn (name &UnfncName) renamed(cases []string, end string) []string {
	mut out := []string{}
	for one in cases {
		mut text := name.leading
		for word in name.words {
			text += if word.ignored { word.word } else { unfnc_to_case(one, word.word) }
		}
		text += name.trailing + end
		if text !in out {
			out << text
		}
	}
	return out
}

// unfnc_disjunction ports `new Intl.ListFormat('en-US', {type: 'disjunction'}).format(words)`.
fn unfnc_disjunction(words []string) string {
	return match words.len {
		0 { '' }
		1 { words[0] }
		2 { '${words[0]} or ${words[1]}' }
		else { '${words[..words.len - 1].join(', ')}, or ${words[words.len - 1]}' }
	}
}

fn unfnc_quoted(words []string) string {
	return unfnc_disjunction(words.map('`' + it + '`'))
}

fn unfnc_cases_text(cases []string) string {
	return unfnc_disjunction(cases.map(unfnc_case_names[it]))
}

// UnfncRoot is an item of `directoryRoots`: a path or a regular expression.
struct UnfncRoot {
	path     string
	patterns []UncRegexp
}

fn (mut c Checker) unfnc_roots(o OptionObject) ![]UnfncRoot {
	mut out := []UnfncRoot{}
	for item in (o.values['directoryRoots'] or { return out }).as_array() {
		if item is string {
			out << UnfncRoot{
				path: item
			}
		} else {
			out << UnfncRoot{
				patterns: [c.unc_option_regexp(item)!]
			}
		}
	}
	return out
}

// unfnc_is_root ports isDirectoryRoot: a regular expression is made again for each path.
fn unfnc_is_root(path string, roots []UnfncRoot) bool {
	for root in roots {
		if root.patterns.len == 0 {
			if path == root.path {
				return true
			}
			continue
		}
		mut pattern := root.patterns[0]
		if unc_regexp_test(mut pattern, path) {
			return true
		}
	}
	return false
}

// unfnc_directories_to_check ports getDirectoriesToCheck.
fn unfnc_directories_to_check(segments []string, roots []UnfncRoot) []string {
	mut directories := []string{}
	mut path := ''
	for directory in segments {
		path = if path == '' { directory } else { '${path}/${directory}' }
		if unfnc_is_root(path, roots) {
			directories.clear()
		} else if path !in unfnc_reserved_directories
			&& unnames_lower(path) !in unfnc_any_case_reserved_directories {
			directories << directory
		}
	}
	return directories
}

fn (mut c Checker) lint_unicorn_filename_case(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	opts := unfnc_options(c.rule_options(unicorn_filename_case))!
	mut ignore := c.unc_option_regexps(opts.options, 'ignore')!
	roots := c.unfnc_roots(opts.options)!
	stats.checked++
	mut findings := []Finding{}
	if finding := c.unfnc_problem(c.unnames_file_path(abs_path), opts, mut ignore, roots) {
		findings << finding
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

fn (mut c Checker) unfnc_problem(abs_path string, opts UnfncOptions, mut ignore []UncRegexp, roots []UnfncRoot) ?Finding {
	separator := os.path_separator
	relative := importx.relative(os.getwd(), abs_path)
	inside := relative != '' && relative != '..' && !relative.starts_with('..' + separator)
		&& !os.is_abs_path(relative)
	segments := if inside { relative.split(separator) } else { [importx.basename(abs_path)] }
	for segment in segments {
		for mut pattern in ignore {
			if unc_regexp_test(mut pattern, segment) {
				return none
			}
		}
	}
	if opts.check_directories {
		for directory in unfnc_directories_to_check(segments[..segments.len - 1], roots) {
			name := unfnc_split_name(directory)
			if directory.starts_with('$') || name.is_valid(opts.cases) {
				continue
			}
			return Finding{
				stmt:       c.position_at(0)
				no_end:     true
				message_id: 'directory-case'
				data:       {
					'directory':          directory
					'chosenCases':        unfnc_cases_text(opts.cases)
					'renamedDirectories': unfnc_quoted(name.renamed(opts.cases, ''))
				}
			}
		}
	}
	basename := segments[segments.len - 1]
	extension := importx.extname(basename)
	lower_extension := unnames_lower(extension)
	stem := basename[..basename.len - extension.len]
	filename := if opts.multiple_file_extensions { stem.all_before('.') } else { stem }
	name := unfnc_split_name(filename)
	if stem + lower_extension in unfnc_reserved_basenames || filename.starts_with('$')
		|| name.is_valid(opts.cases) {
		if extension == lower_extension {
			return none
		}
		return Finding{
			stmt:       c.position_at(0)
			no_end:     true
			message_id: 'filename-extension'
			data:       {
				'filename':  stem + lower_extension
				'extension': extension
			}
		}
	}
	return Finding{
		stmt:       c.position_at(0)
		no_end:     true
		message_id: 'filename-case'
		data:       {
			'chosenCases':      unfnc_cases_text(opts.cases)
			'renamedFilenames': unfnc_quoted(name.renamed(opts.cases, stem[filename.len..] +
				lower_extension))
		}
	}
}

// uncss_filename_case is the rule on a .css file, where the column of its report is 0.
fn (mut f CssFile) uncss_filename_case() ! {
	mut c := f.checker
	opts := unfnc_options(f.options)!
	mut ignore := c.unc_option_regexps(opts.options, 'ignore')!
	roots := c.unfnc_roots(opts.options)!
	finding := c.unfnc_problem(f.path, opts, mut ignore, roots) or { return }
	f.uncss_on_root()
	f.report(finding, 0, Place{1, 0}, Place{1, 0})
}
