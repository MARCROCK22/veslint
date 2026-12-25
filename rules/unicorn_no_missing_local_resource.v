module rules

import css { Node }
import globs
import importx
import json2
import os
import time

// Port of the `unicorn/no-missing-local-resource` rule of eslint-plugin-unicorn 81.0.2, with its fix and
// its option (`ignore`), for `new URL(path, import.meta.url)` and for CSS. The listeners for HTML and
// Markdown have no use here.

const unnmlr_messages = {
	'missing':        'Resource `{{resource}}` does not exist.'
	'incorrect-case': 'Resource path has incorrect casing. Use `{{resource}}`.'
}

// UnnmlrResource is the result of getLocalResource.
struct UnnmlrResource {
	path          string
	raw_path      string
	suffix        string
	is_normalized bool
}

// UnnmlrResult is the result of getResourceResult: corrected_path is '' when the path has the case of
// the files.
struct UnnmlrResult {
	exists         bool
	corrected_path string
}

fn unnmlr_options(options []json2.Any) ![]string {
	o := option_object(unicorn_no_missing_local_resource, options, ['ignore'])!
	ignore := o.string_list('ignore')!
	if '' in ignore {
		return error('option `ignore` of `${unicorn_no_missing_local_resource}` must not have an empty pattern')
	}
	return ignore
}

// unnmlr_check_options is unnmlr_options for check_options.
fn unnmlr_check_options(options []json2.Any) !bool {
	unnmlr_options(options)!
	return true
}

// unnmlr_trim ports getTrimmedUrlRange: where the text without the characters up to U+0020 of its start
// and of its end is.
fn unnmlr_trim(value string) (int, int) {
	mut start := 0
	mut end := value.len
	for start < end && value[start] <= 32 {
		start++
	}
	for end > start && value[end - 1] <= 32 {
		end--
	}
	return start, end
}

// unnmlr_run_end is where the match of /(?:%[\da-f]{2})+/iu at `start` ends, `start` without one.
fn unnmlr_run_end(value string, start int) int {
	mut end := start
	for end + 2 < value.len && value[end] == `%` && value[end + 1].is_hex_digit()
		&& value[end + 2].is_hex_digit() {
		end += 3
	}
	return end
}

// unnmlr_decode ports decodePercentEncoded.
fn unnmlr_decode(value string) string {
	if !value.contains('%') {
		return value
	}
	if decoded := stv_uri_decode(utf16_units(value), '') {
		return utf16_to_string(decoded)
	}
	mut out := ''
	mut i := 0
	for i < value.len {
		end := unnmlr_run_end(value, i)
		if end == i {
			out += value[i..i + 1]
			i++
			continue
		}
		out += if decoded := stv_uri_decode(utf16_units(value[i..end]), '') {
			utf16_to_string(decoded)
		} else {
			value[i..end]
		}
		i = end
	}
	return out
}

// unnmlr_encode ports encodePercentEncoded: every byte as `%XX`.
fn unnmlr_encode(value string) string {
	mut out := ''
	for b in value.bytes() {
		out += '%' + b.hex().to_upper()
	}
	return out
}

fn unnmlr_has_scheme(value string) bool {
	// /^[a-z][\d+\-.a-z]*:/i
	if value == '' || !value[0].is_letter() {
		return false
	}
	for b in value.bytes() {
		if b == `:` {
			return true
		}
		if !b.is_letter() && !b.is_digit() && b !in [`+`, `-`, `.`] {
			return false
		}
	}
	return false
}

// unnmlr_local_resource ports getLocalResource for a value without character references.
fn unnmlr_local_resource(resource string) ?UnnmlrResource {
	mut path_end := resource.len
	for i, b in resource.bytes() {
		if b in [`?`, `#`] {
			path_end = i
			break
		}
	}
	raw_path := resource[..path_end]
	slashed := raw_path.replace('\\', '/')
	if slashed == '' || slashed.starts_with('/') || unnmlr_has_scheme(slashed) {
		return none
	}
	parts := slashed.split('/').map(unnmlr_decode(it))
	if parts.any(it.contains_any('/\\')) {
		return none
	}
	decoded_path := parts.join('/')
	// A final dot segment resolves to a directory URL and needs a trailing slash.
	normalized := importx.posix_normalize(if parts.last() in ['.', '..'] {
		decoded_path + '/'
	} else {
		decoded_path
	})
	path := if raw_path.starts_with('./') && !normalized.starts_with('.') {
		'./' + normalized
	} else {
		normalized
	}
	return UnnmlrResource{
		path:          path
		raw_path:      raw_path
		suffix:        resource[path_end..]
		is_normalized: slashed != raw_path || path != decoded_path
	}
}

// unnmlr_corrected_part ports getCorrectedResourcePart.
fn unnmlr_corrected_part(raw_part string, corrected string) string {
	decoded := unnmlr_decode(raw_part)
	if decoded == corrected {
		return raw_part
	}
	units := utf16_units(corrected)
	if utf16_units(decoded).len != units.len {
		return utf16_to_string(stv_uri_encode(units, '') or { units })
	}
	mut out := ''
	mut copied := 0 // the units of `corrected` in `out`
	mut i := 0
	for i < raw_part.len {
		end := unnmlr_run_end(raw_part, i)
		if end == i {
			i++
			continue
		}
		encoded := raw_part[i..end]
		decoded_run := unnmlr_decode(encoded)
		start := utf16_units(unnmlr_decode(raw_part[..i])).len
		stop := start + utf16_units(decoded_run).len
		if start < copied || stop > units.len {
			i = end
			continue
		}
		corrected_run := utf16_to_string(units[start..stop])
		out += utf16_to_string(units[copied..start])
		out += if corrected_run == decoded_run { encoded } else { unnmlr_encode(corrected_run) }
		copied = stop
		i = end
	}
	return out + utf16_to_string(units[copied..])
}

// unnmlr_project_directory ports getProjectDirectory: the directory with the `.git`, or the one veslint
// runs in.
fn unnmlr_project_directory(document_directory string) string {
	mut directory := document_directory
	for !os.exists(directory + os.path_separator + '.git') {
		parent := importx.dirname(directory)
		if parent == directory {
			return os.getwd()
		}
		directory = parent
	}
	return directory
}

fn unnmlr_exists(resource string, requires_directory bool) bool {
	return if requires_directory { os.is_dir(resource) } else { os.exists(resource) }
}

// unnmlr_entry is the name of the directory's entry that `part` stands for: the same one, or the only
// one that differs in its case; '' for none.
fn unnmlr_entry(entries []string, part string) string {
	if part in entries {
		return part
	}
	lower := uncomments_lower(part)
	same := entries.filter(uncomments_lower(it) == lower)
	return if same.len == 1 { same[0] } else { '' }
}

// unnmlr_result ports getResourceResult; none for a resource outside the project, or an ignored one.
fn unnmlr_result(resource_path string, document_directory string, project_directory string, ignore []string) !(bool, UnnmlrResult) {
	resource := importx.resolve(document_directory, resource_path)
	relative := importx.relative(project_directory, resource).replace(os.path_separator, '/')
	if relative == '..' || relative.starts_with('../') || importx.is_absolute(relative) {
		return false, UnnmlrResult{}
	}
	for pattern in ignore {
		if globs.minimatch(relative, pattern, globs.MinimatchOptions{
			nocomment: true
			nonegate:  true
		})!
		{
			return false, UnnmlrResult{}
		}
	}
	requires_directory := resource_path.ends_with('/')
	mut directory := document_directory
	mut has_incorrect_case := false
	mut corrected := []string{}
	for part in resource_path.split('/') {
		if part in ['', '.', '..'] {
			directory += os.path_separator + part
			corrected << part
			continue
		}
		entries := os.ls(directory) or {
			return true, UnnmlrResult{
				exists: unnmlr_exists(resource, requires_directory)
			}
		}
		entry := unnmlr_entry(entries, part)
		if entry == '' {
			return true, UnnmlrResult{}
		}
		has_incorrect_case = has_incorrect_case || entry != part
		corrected << entry
		directory += os.path_separator + entry
	}
	return true, UnnmlrResult{
		exists:         unnmlr_exists(directory, requires_directory)
		corrected_path: if has_incorrect_case { corrected.join('/') } else { '' }
	}
}

// UncssResources looks for the resources of a file.
struct UncssResources {
	ignore             []string
	document_directory string
mut:
	project_directory string
}

// UncssResourceProblem is what getResourceProblem reports, when `found`: the problem without its place,
// and the part of the text it is on, -1 when the value is not written as it is.
struct UncssResourceProblem {
	found   bool
	start   int = -1
	end     int = -1
	finding Finding
}

fn uncss_resources(ignore []string, path string) UncssResources {
	return UncssResources{
		ignore:             ignore
		document_directory: importx.dirname(importx.resolve(os.getwd(), path))
	}
}

// problem ports getResourceProblem, for a value without character references; `value_start` is where it is
// in the text, -1 when it is not written as it is.
fn (mut r UncssResources) problem(value string, value_start int) !UncssResourceProblem {
	start, end := unnmlr_trim(value)
	resource := value[start..end]
	local := unnmlr_local_resource(resource) or { return UncssResourceProblem{} }
	if r.project_directory == '' {
		r.project_directory = unnmlr_project_directory(r.document_directory)
	}
	checked, result := unnmlr_result(local.path, r.document_directory, r.project_directory, r.ignore)!
	if !checked || (result.exists && result.corrected_path == '') {
		return UncssResourceProblem{}
	}
	has_range := value_start >= 0
	from := if has_range { value_start + start } else { -1 }
	to := if has_range { from + resource.len } else { -1 }
	if !result.exists {
		return UncssResourceProblem{
			found:   true
			start:   from
			end:     to
			finding: Finding{
				message_id: 'missing'
				data:       {
					'resource': resource
				}
			}
		}
	}
	corrected := if local.is_normalized {
		result.corrected_path
	} else {
		unnmlr_corrected_path(local.raw_path, result.corrected_path)
	} + local.suffix
	can_fix := has_range && !local.is_normalized
		&& !unnmlr_changes_length(local.raw_path, result.corrected_path)
	return UncssResourceProblem{
		found:   true
		start:   from
		end:     to
		finding: Finding{
			message_id: 'incorrect-case'
			data:       {
				'resource': corrected
			}
			has_fix:    can_fix
			fix:        if can_fix { fix_replace_range(from, to, corrected) } else { Fix{} }
		}
	}
}

// uncss_value_start ports getCssValueRange: where the value of a string or a `url()` is in the text, -1
// when it is not written as it is.
fn (f &CssFile) uncss_value_start(node &Node) int {
	mut at := node.start
	if node.kind == .url {
		at += (f.text(node).index('(') or { return -1 }) + 1
	}
	for at < node.end && f.src[at] <= 32 {
		at++
	}
	if at < node.end && f.src[at] in [`"`, `'`] {
		end := at + 1 + node.value.len
		if end >= node.end || f.src[end] != f.src[at] {
			return -1
		}
		at++
	}
	return if f.src[at..node.end].starts_with(node.value) { at } else { -1 }
}

// uncss_no_missing_local_resource is the rule on a .css file.
fn (mut f CssFile) uncss_no_missing_local_resource() ! {
	mut resources := uncss_resources(unnmlr_options(f.options)!, f.path)
	for url in f.uncss_urls() {
		node := url.node
		if f.language.template_keys.any(node.value.contains(it)) {
			continue
		}
		problem := resources.problem(node.value, f.uncss_value_start(node))!
		if !problem.found {
			continue
		}
		f.at(url.step, url.selector)
		if problem.start < 0 {
			f.report_node(node, problem.finding)
		} else {
			f.uncss_report_indexes(problem.start, problem.end, problem.finding)
		}
	}
}

fn (mut c Checker) lint_unicorn_no_missing_local_resource(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	ignore := unnmlr_options(c.rule_options(unicorn_no_missing_local_resource))!
	t := c.es_tree(root, abs_path) or { return findings }
	mut resources := uncss_resources(ignore, abs_path)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .new_expression {
			continue
		}
		argument := unc_module_relative_url_argument(t, node)
		if argument < 0 {
			continue
		}
		stats.checked++
		resource_node := un_unwrap_ts_expression(t, argument)
		value := un_static_string_value(t, resource_node) or { continue }
		if value.contains_any('\t\n\r') {
			continue
		}
		// The place of the value in the string, when it is written as it is.
		text := c.un_text(t, resource_node)
		has_range := text.len >= 2 && text[1..text.len - 1] == value
		problem := resources.problem(value, if has_range {
			t.nodes[resource_node].start + 1
		} else {
			-1
		})!
		if problem.found {
			findings << Finding{
				...problem.finding
				stmt:     if has_range {
					c.position_range(problem.start, problem.end)
				} else {
					c.es_tree_position(t, resource_node)
				}
				text_loc: has_range
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unnmlr_corrected_path ports getCorrectedResourcePath.
fn unnmlr_corrected_path(raw_path string, corrected_path string) string {
	corrected := corrected_path.split('/')
	mut parts := []string{}
	for i, part in raw_path.split('/') {
		parts << if i < corrected.len { unnmlr_corrected_part(part, corrected[i]) } else { part }
	}
	return parts.join('/')
}

// unnmlr_changes_length ports hasLengthChangingCaseMapping.
fn unnmlr_changes_length(raw_path string, corrected_path string) bool {
	corrected := corrected_path.split('/')
	for i, part in raw_path.split('/') {
		if i < corrected.len
			&& utf16_units(unnmlr_decode(part)).len != utf16_units(corrected[i]).len {
			return true
		}
	}
	return false
}
