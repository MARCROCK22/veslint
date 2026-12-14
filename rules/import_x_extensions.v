module rules

import globs
import importx
import json2
import os
import time

// Port of the `import-x/extensions` rule of eslint-plugin-import-x 4.20.1, with its options, its fixes
// and its suggestions.

const ix_extensions_messages = {
	'missing':          'Missing file extension for "{{importPath}}", but it cannot be determined automatically. Add the extension manually or configure an import resolver.'
	'missingKnown':     'Missing file extension "{{extension}}" for "{{importPath}}"'
	'unexpected':       'Unexpected use of file extension "{{extension}}" for "{{importPath}}"'
	'addMissing':       'Add "{{extension}}" file extension from "{{importPath}}" into "{{fixedImportPath}}"'
	'removeUnexpected': 'Remove unexpected "{{extension}}" file extension from "{{importPath}}" into "{{fixedImportPath}}"'
	'error':            ix_resolve_error
}

// IxOverride is an item of pathGroupOverrides.
struct IxOverride {
	pattern string
	options globs.MinimatchOptions
	ignore  bool
}

struct IxExtensions {
mut:
	fallback       string = 'never'
	pattern        map[string]string
	has_packages   bool // ignorePackages
	types          bool
	self_reference bool
	overrides      []IxOverride
	fix            bool
}

// ix_minimatch_options reads the options of minimatch written in a setting.
fn ix_minimatch_options(value json2.Any) globs.MinimatchOptions {
	values := value.as_map()
	on := fn [values] (name string) bool {
		given := values[name] or { return false }
		return importx.is_truthy(given)
	}
	return globs.MinimatchOptions{
		dot:                       on('dot')
		match_base:                on('matchBase')
		nocomment:                 on('nocomment')
		nonegate:                  on('nonegate')
		flip_negate:               on('flipNegate')
		nobrace:                   on('nobrace')
		noglobstar:                on('noglobstar')
		noext:                     on('noext')
		nocase:                    on('nocase')
		partial:                   on('partial')
		preserve_multiple_slashes: on('preserveMultipleSlashes')
		windows_paths_no_escape:   on('windowsPathsNoEscape')
	}
}

// ix_extensions_options ports buildProperties.
fn ix_extensions_options(options []json2.Any) !IxExtensions {
	mut out := IxExtensions{}
	for item in options {
		if item is string {
			out.fallback = item
			continue
		}
		if item !is map[string]json2.Any {
			return error('the options of `${import_x_extensions}` must be texts and objects')
		}
		mut values := item.as_map()
		is_set := fn [values] (name string) bool {
			return (values[name] or { return false }) !is json2.Null
		}
		if is_set('fix') {
			out.fix = importx.is_truthy(values['fix'] or { json2.Any(false) })
		}
		overrides := values['pathGroupOverrides'] or { json2.Any(json2.null) }
		if !is_set('pattern') && !is_set('ignorePackages') && !is_set('checkTypeImports')
			&& !is_set('checkSelfReference') && overrides !is []json2.Any {
			for key, value in values {
				out.pattern[key] = value.str()
			}
			continue
		}
		if pattern := values['pattern'] {
			if pattern is map[string]json2.Any {
				for key, value in pattern {
					out.pattern[key] = value.str()
				}
			}
		}
		if value := values['ignorePackages'] {
			if value is bool {
				out.has_packages = value
			}
		}
		if value := values['checkTypeImports'] {
			if value is bool {
				out.types = value
			}
		}
		if value := values['checkSelfReference'] {
			if value is bool {
				out.self_reference = value
			}
		}
		if overrides is []json2.Any {
			out.overrides = []
			for entry in overrides {
				override := entry.as_map()
				out.overrides << IxOverride{
					pattern: (override['pattern'] or { json2.Any('') }).str()
					options: if given := override['patternOptions'] {
						ix_minimatch_options(given)
					} else {
						globs.MinimatchOptions{
							nocomment: true
						}
					}
					ignore:  (override['action'] or { json2.Any('') }).str() == 'ignore'
				}
			}
		}
	}
	if out.fallback == 'ignorePackages' {
		out.fallback = 'always'
		out.has_packages = true
	}
	return out
}

fn (o &IxExtensions) modifier(extension string) string {
	found := o.pattern[extension] or { '' }
	return if found == '' { o.fallback } else { found }
}

fn (o &IxExtensions) is_required(extension string, is_package bool) bool {
	return o.modifier(extension) == 'always' && (!o.has_packages || !is_package)
}

fn (o &IxExtensions) is_forbidden(extension string) bool {
	return o.modifier(extension) == 'never'
}

// ix_parse_path ports parsePath: a path, its query and its hash. A `#` at the start is an import of the
// package itself.
fn ix_parse_path(path string) (string, string, string) {
	mut hash := path.index('#') or { -1 }
	mut query := path.index('?') or { -1 }
	if hash <= 0 {
		hash = path.len
	}
	if query < 0 || query > hash {
		query = hash
	}
	return path[..query], path[query..hash], path[hash..]
}

// ix_is_dts ports dtsRe.
fn ix_is_dts(path string) bool {
	return path.ends_with('.d.ts') || path.ends_with('.d.mts') || path.ends_with('.d.cts')
}

// ix_is_root_module ports isExternalRootModule.
fn ix_is_root_module(name string) bool {
	if name in ['.', '..'] {
		return false
	}
	slashes := name.count('/')
	return slashes == 0 || (importx.is_scoped(name) && slashes <= 1)
}

// ix_append_extension ports appendExtension.
fn ix_append_extension(path string, extension string) string {
	if path.ends_with('/') || path.ends_with('\\') || path.ends_with('.') {
		return ix_index_path(path, extension)
	}
	return path + '.' + extension
}

fn ix_index_path(path string, extension string) string {
	return (if path.ends_with('/') { path[..path.len - 1] } else { path }) + '/index.' + extension
}

// ix_base_without is path.basename(path, extension).
fn ix_base_without(path string, extension string) string {
	base := importx.basename(path)
	return if base != extension { base.trim_string_right(extension) } else { base }
}

// ix_is_alias ports isExtensionAlias: the file is the path with another extension.
fn ix_is_alias(request string, path string) bool {
	if path == '' {
		return false
	}
	a := importx.extname(request)
	b := importx.extname(path)
	return a != '' && b != '' && a != b && ix_base_without(request, a) == ix_base_without(path, b)
}

// ix_has_runtime_file ports hasRuntimeFile.
fn ix_has_runtime_file(path string, extension string) bool {
	if !ix_is_dts(path) {
		return true
	}
	return os.exists(path.all_before_last('.d.') + '.' + extension)
}

// ix_replace_path ports replaceImportPath: the text of the string with another path.
fn ix_replace_path(raw string, path string) string {
	if raw.len < 3 || raw[0] !in [`'`, `"`] || raw[raw.len - 1] != raw[0]
		|| raw.contains_any('\n\r') || raw.contains(' ') || raw.contains(' ') {
		return raw
	}
	return raw[..1] + path + raw[..1]
}

// IxExtensionsRule is the rule at work on a file.
struct IxExtensionsRule {
	options IxExtensions
mut:
	modules  IxModules
	own_name ?string
}

// infer ports inferExtension: the extension, and whether there are several.
fn (mut r IxExtensionsRule) infer(extension string, path string, request string, is_package bool) (string, bool) {
	if importx.extname(request) != '' {
		return extension, false
	}
	mut found := []string{}
	for candidate in r.options.pattern.keys() {
		if !r.options.is_required(candidate, is_package) {
			continue
		}
		other := r.modules.path(ix_append_extension(request, candidate))
		if other == '' {
			continue
		}
		matches := if path != '' {
			other == path && ix_has_runtime_file(path, candidate)
		} else {
			importx.basename(other).ends_with('.' + candidate)
				|| ix_is_alias(ix_append_extension(request, candidate), other)
		}
		if matches {
			found << candidate
		}
	}
	if found.len > 1 {
		return '', true
	}
	return if found.len == 1 { found[0] } else { extension }, false
}

// fixed ports computeFixedPathname.
fn (mut r IxExtensionsRule) fixed(request string, extension string, path string) string {
	if extension == '' {
		return ''
	}
	appended := ix_append_extension(request, extension)
	if path == '' {
		return appended
	}
	if ix_base_without(path, '.' + extension) == 'index' {
		index := ix_index_path(request, extension)
		if r.modules.path(index) == path {
			return index
		}
	}
	return if r.modules.path(appended) == path { appended } else { '' }
}

// is_self_reference ports isSelfReference.
fn (mut r IxExtensionsRule) is_self_reference(request string) bool {
	if request == '' || !(request[0].is_alnum() || request[0] == `_`) {
		return false
	}
	own := r.own_name or {
		name := r.modules.resolver.package_name(r.modules.file)
		r.own_name = name
		name
	}
	return request.all_before('/') == own
}

fn (mut c Checker) lint_import_x_extensions(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	o := ix_extensions_options(c.rule_options(import_x_extensions))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	mut r := IxExtensionsRule{
		options: o
		modules: c.ix_modules_of(abs_path) or { return findings }
	}
	for source in c.ix_sources(t, IxVisitorOptions{ commonjs: true }) {
		if source.value == '' {
			continue
		}
		stats.checked++
		mut overridden := false
		mut ignored := false
		for override in o.overrides {
			if globs.minimatch(source.value, override.pattern, override.options)! {
				overridden = true
				ignored = override.ignore
				break
			}
		}
		if ignored || (!overridden && r.modules.resolver.is_builtin_module(source.value, '')) {
			continue
		}
		request, query, hash := ix_parse_path(source.value)
		if !overridden && ix_is_root_module(request) {
			continue
		}
		path := r.modules.path(request)
		is_dts := ix_is_dts(path)
		mut extension := importx.extname(if path == '' || is_dts || ix_is_alias(request, path) {
			request
		} else {
			path
		}).trim_string_left('.')
		is_package := r.modules.resolver.is_external_module(request, path, abs_path)
			|| importx.is_scoped(request) || (o.self_reference && r.is_self_reference(request))
		if !o.types && ix_is_type_only(t, source.importer) {
			continue
		}
		raw := t.string_of(source.source, .raw) or { c.src[t.nodes[source.source].start..t.nodes[source.source].end] }
		mut finding := Finding{
			stmt: c.es_tree_position(t, source.source)
		}
		mut suggested := [][]string{} // message, path
		if extension == '' || !request.ends_with('.' + extension) {
			if is_dts && extension == '' && is_package {
				continue
			}
			mut inferred := extension
			mut ambiguous := false
			if extension == '' || !o.is_forbidden(extension) {
				inferred, ambiguous = r.infer(extension, path, request, !overridden && is_package)
			}
			if path != '' && extension == '' && !ambiguous && inferred == ''
				&& !(is_dts && ['js', 'jsx', 'mjs', 'cjs'].any(ix_has_runtime_file(path, it))) {
				continue
			}
			extension = inferred
			if !ambiguous && (!o.is_required(extension, !overridden && is_package)
				|| o.is_forbidden(extension)) {
				continue
			}
			mut fixed := r.fixed(request, extension, path)
			finding = Finding{
				...finding
				message_id: if extension == '' { 'missing' } else { 'missingKnown' }
				data:       {
					'extension':  extension
					'importPath': source.value
				}
			}
			if fixed != '' {
				suggested << ['addMissing', fixed + query + hash]
			}
		} else {
			if !o.is_forbidden(extension) {
				continue
			}
			// isResolvableWithoutExtension
			short := request[..request.len - importx.extname(request).len]
			if (r.modules.resolve(short) or { '\0' }) != (r.modules.resolve(request) or { '\0' }) {
				continue
			}
			bare := request[..request.len - extension.len - 1]
			finding = Finding{
				...finding
				message_id: 'unexpected'
				data:       {
					'extension':  extension
					'importPath': source.value
				}
			}
			if bare.ends_with('/index') {
				dir := bare[..bare.len - 6]
				if (r.modules.resolve(dir) or { '\0' }) == (r.modules.resolve(request) or { '\0' }) {
					suggested << ['removeUnexpected', dir + query + hash]
				}
			}
			suggested << ['removeUnexpected', bare + query + hash]
		}
		mut suggestions := []Suggestion{}
		for i, item in suggested {
			fix := fix_replace_range(t.nodes[source.source].start, t.nodes[source.source].end,
				ix_replace_path(raw, item[1]))
			if o.fix {
				if i == 0 {
					finding = c.with_fixes(finding, [fix])!
				}
				continue
			}
			_, suggestion := c.suggestion(item[0], {
				'extension':       extension
				'importPath':      source.value
				'fixedImportPath': item[1]
			}, [fix])!
			suggestions << suggestion
		}
		findings << Finding{
			...finding
			suggestions: suggestions
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return r.modules.finish(findings)
}
