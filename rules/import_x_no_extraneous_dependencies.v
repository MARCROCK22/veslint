module rules

import css { Place }
import importx
import json2
import os
import time
import treesitter { Ident }

// Port of the `import-x/no-extraneous-dependencies` rule of eslint-plugin-import-x 4.20.4, with its
// options.

const ix_no_extraneous_dependencies_messages = {
	'pkgNotFound':   'The package.json file could not be found.'
	'pkgUnparsable': 'The package.json file could not be parsed: {{error}}'
	'devDep':        "'{{packageName}}' should be listed in the project's dependencies, not devDependencies."
	'optDep':        "'{{packageName}}' should be listed in the project's dependencies, not optionalDependencies."
	'missing':       "'{{packageName}}' should be listed in the project's dependencies. Run '{{install}}{{packageName}}' to add it"
	'selfImport':    "'{{packageName}}' may only import itself if the exports field is defined in package.json"
	'error':         ix_resolve_error
}

// IxAllowed is an option that is a boolean or a list of globs of files.
struct IxAllowed {
	always   bool = true
	listed   bool
	patterns []string
}

struct IxNoExtraneousDependencies {
	package_dirs []string
	broken_dirs  bool // one of them is not a text: the plugin reads no package.json then
	dev          IxAllowed
	optional     IxAllowed
	peer         IxAllowed
	bundled      IxAllowed
	internal     bool
	types        bool
	whitelist    []string
	providers    map[string][]string // the metapackages that bring each package
}

fn ix_allowed(o OptionObject, key string) !IxAllowed {
	value := o.values[key] or { return IxAllowed{} }
	return if value is bool {
		IxAllowed{
			always: value
		}
	} else {
		IxAllowed{
			listed:   true
			patterns: o.string_list(key)!
		}
	}
}

fn ix_no_extraneous_dependencies_options(options []json2.Any) !IxNoExtraneousDependencies {
	o := option_object(import_x_no_extraneous_dependencies, options, ['devDependencies',
		'optionalDependencies', 'peerDependencies', 'bundledDependencies', 'packageDir',
		'includeInternal', 'includeTypes', 'whitelist', 'transitiveDependencies'])!
	mut providers := map[string][]string{}
	if value := o.values['transitiveDependencies'] {
		for provider, packages in value.as_map() {
			for name in packages.as_array() {
				providers[name.str()] << provider
			}
		}
	}
	mut package_dirs := []string{}
	mut broken_dirs := false
	if value := o.values['packageDir'] {
		if value is []json2.Any {
			broken_dirs = value.any(it !is string)
			package_dirs = value.map(it.str())
		} else if value.str() != '' {
			package_dirs << value.str()
		}
	}
	return IxNoExtraneousDependencies{
		package_dirs: package_dirs
		broken_dirs:  broken_dirs
		dev:          ix_allowed(o, 'devDependencies')!
		optional:     ix_allowed(o, 'optionalDependencies')!
		peer:         ix_allowed(o, 'peerDependencies')!
		bundled:      ix_allowed(o, 'bundledDependencies')!
		internal:     o.bool_value('includeInternal')!
		types:        o.bool_value('includeTypes')!
		whitelist:    ix_texts_among(o, 'whitelist')
		providers:    providers
	}
}

// allows ports testConfig for a file.
fn (a &IxAllowed) allows(file string) bool {
	return if a.listed { ix_is_file_allowed(a.patterns, file) } else { a.always }
}

// ix_install_command ports getNpmInstallCommand: the client ESLint was started with.
fn ix_install_command() string {
	client := os.getenv('npm_config_user_agent').all_before('/')
	return match client {
		'yarn', 'pnpm', 'bun' { '${client} add ' }
		'deno' { 'deno add npm:' }
		else { 'npm i ' }
	}
}

// IxDependencies are the dependencies some package.json files declare.
struct IxDependencies {
mut:
	names    map[string]bool
	dev      map[string]bool
	optional map[string]bool
	peer     map[string]bool
	bundled  map[string]bool
}

fn (d &IxDependencies) is_empty() bool {
	return d.names.len == 0 && d.dev.len == 0 && d.optional.len == 0 && d.peer.len == 0
		&& d.bundled.len == 0
}

// add ports extractDepFields and mergeDependencyFields.
fn (mut d IxDependencies) add(data map[string]json2.Any) {
	for name in ix_keys(data['dependencies'] or { json2.Any('') }) {
		d.names[name] = true
	}
	for name in ix_keys(data['devDependencies'] or { json2.Any('') }) {
		d.dev[name] = true
	}
	for name in ix_keys(data['optionalDependencies'] or { json2.Any('') }) {
		d.optional[name] = true
	}
	for name in ix_keys(data['peerDependencies'] or { json2.Any('') }) {
		d.peer[name] = true
	}
	mut bundled := data['bundleDependencies'] or { json2.Any('') }
	if !importx.is_truthy(bundled) {
		bundled = data['bundledDependencies'] or { json2.Any('') }
	}
	for name in if bundled is []json2.Any { bundled.map(it.str()) } else { ix_keys(bundled) } {
		d.bundled[name] = true
	}
}

// ix_keys ports Object.keys of a value.
fn ix_keys(value json2.Any) []string {
	return match value {
		map[string]json2.Any { value.keys() }
		[]json2.Any { []string{len: value.len, init: index.str()} }
		else { []string{} }
	}
}

// IxDeclared tells where a package is declared.
struct IxDeclared {
mut:
	names    bool
	dev      bool
	optional bool
	peer     bool
	bundled  bool
}

// add ports checkDependencyDeclaration: the package, or one it is in.
fn (mut d IxDeclared) add(dependencies &IxDependencies, package_name string) {
	parts := package_name.split('/')
	for i, part in parts {
		if part.starts_with('@') {
			continue
		}
		name := parts[..i + 1].join('/')
		d.names = d.names || name in dependencies.names
		d.dev = d.dev || name in dependencies.dev
		d.optional = d.optional || name in dependencies.optional
		d.peer = d.peer || name in dependencies.peer
		d.bundled = d.bundled || name in dependencies.bundled
	}
}

// IxExtraneous is the rule at work on a file.
struct IxExtraneous {
	options      IxNoExtraneousDependencies
	dependencies IxDependencies
	dev          bool
	optional     bool
	peer         bool
	bundled      bool
	own_name     ?string
	own_exports  bool
mut:
	modules IxModules
}

fn (e &IxExtraneous) allows(d IxDeclared) bool {
	return d.names || (e.dev && d.dev) || (e.peer && d.peer) || (e.optional && d.optional)
		|| (e.bundled && d.bundled)
}

// ix_original_name ports getModuleOriginalName.
fn ix_original_name(name string) string {
	parts := name.split('/')
	return if parts[0].starts_with('@') {
		parts[0] + '/' + if parts.len > 1 { parts[1] } else { 'undefined' }
	} else {
		parts[0]
	}
}

// problem ports reportIfMissing: the message and the package of an import, none when it is fine.
fn (mut e IxExtraneous) problem(name string, is_type bool) ?(string, string) {
	if !e.options.types && is_type {
		return none
	}
	path := e.modules.path(name)
	kind := e.modules.kind_at(name, path)
	if kind != .external && (kind != .internal || !e.options.internal) {
		return none
	}
	original := ix_original_name(name)
	mut real := ''
	if path != '' {
		real = e.modules.resolver.package_name(path)
	}
	if own := e.own_name {
		if original == own && (path == '' || real == own) {
			if !e.own_exports && original !in e.options.whitelist {
				return 'selfImport', original
			}
			return none
		}
	}
	if path == '' {
		return none
	}
	mut declared := IxDeclared{}
	declared.add(e.dependencies, original)
	if e.allows(declared) {
		return none
	}
	// What has to be declared is the package the types are for, not `@types/…`.
	mut runtime := ''
	if !is_type && real.starts_with('@types/') {
		runtime = real['@types/'.len..]
		if runtime.contains('__') {
			runtime = '@' + runtime.replace_once('__', '/')
		}
	}
	if real != '' && real != original {
		declared.add(e.dependencies, if runtime != '' { runtime } else { real })
		if e.allows(declared) {
			return none
		}
	}
	package_name := if runtime != '' {
		runtime
	} else if real != '' {
		real
	} else {
		original
	}
	if package_name in e.options.whitelist || (real != '' && real in e.options.whitelist) {
		return none
	}
	if runtime != '' {
		declared = IxDeclared{}
		declared.add(e.dependencies, runtime)
	}
	if providers := e.options.providers[package_name] {
		for provider in providers {
			declared.add(e.dependencies, provider)
		}
		if e.allows(declared) {
			return none
		}
	}
	if declared.dev && !e.dev {
		return 'devDep', package_name
	}
	if declared.optional && !e.optional {
		return 'optDep', package_name
	}
	return 'missing', package_name
}

// ix_package_finding is a report on no place of the file (`{ line: 0, column: 0 }`).
fn ix_package_finding(message_id string, data map[string]string) Finding {
	return Finding{
		stmt:       Ident{
			row:      -1
			end_byte: -1
		}
		message_id: message_id
		data:       data
		no_end:     true
	}
}

// uncss_read_package_dirs adds the dependencies of the package.json of each `packageDir`; with one that
// is not there, or is not read, it gives the report of it.
fn (o &IxNoExtraneousDependencies) uncss_read_package_dirs(mut resolver importx.Resolver, mut dependencies IxDependencies) []Finding {
	mut findings := []Finding{}
	for dir in if o.broken_dirs { []string{} } else { o.package_dirs } {
		path := importx.join(importx.resolve(os.getwd(), dir), 'package.json')
		if found := resolver.strict_package(path) {
			dependencies.add(found.data)
		} else if o.package_dirs.len == 1 {
			if !os.exists(path) {
				findings << ix_package_finding('pkgNotFound', {})
			} else {
				findings << ix_package_finding('pkgUnparsable', {
					'error': v8_json_error(os.read_file(path) or { '' })
				})
			}
		}
	}
	return findings
}

// uncss_no_extraneous_dependencies is the rule on a .css file, which imports nothing the plugin knows of:
// all it says is that there is no package.json where the option says.
fn (mut f CssFile) uncss_no_extraneous_dependencies() ! {
	o := ix_no_extraneous_dependencies_options(f.options)!
	mut modules := f.checker.ix_modules_of(f.path) or { return }
	mut dependencies := IxDependencies{}
	f.uncss_created()
	for finding in o.uncss_read_package_dirs(mut modules.resolver, mut dependencies) {
		f.report(finding, 0, Place{0, 0}, Place{0, 0})
	}
}

fn (mut c Checker) lint_import_x_no_extraneous_dependencies(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	o := ix_no_extraneous_dependencies_options(c.rule_options(import_x_no_extraneous_dependencies))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	mut modules := c.ix_modules_of(abs_path) or { return findings }
	mut dependencies := IxDependencies{}
	own := modules.resolver.own_manifest(abs_path)
	if found := own {
		dependencies.add(found.data)
	}
	findings << o.uncss_read_package_dirs(mut modules.resolver, mut dependencies)
	failed := o.broken_dirs || findings.len > 0
	has_package := modules.resolver.package_directory(abs_path) != none
	if own == none && o.package_dirs.len == 0 && !has_package {
		return findings
	}
	mut own_name := ?string(none)
	mut own_exports := false
	if found := own {
		if found.name() != '' {
			own_name = found.name()
		}
		own_exports = importx.is_truthy(found.data['exports'] or { json2.Any(json2.null) })
	}
	mut rule := IxExtraneous{
		options:      o
		dependencies: if failed { IxDependencies{} } else { dependencies }
		dev:          o.dev.allows(abs_path)
		optional:     o.optional.allows(abs_path)
		peer:         o.peer.allows(abs_path)
		bundled:      o.bundled.allows(abs_path)
		own_name:     own_name
		own_exports:  own_exports
		modules:      modules
	}
	for source in c.ix_sources(t, IxVisitorOptions{ commonjs: true }) {
		stats.checked++
		message_id, name := rule.problem(source.value, ix_is_type_only(t, source.importer)) or {
			continue
		}
		mut data := {
			'packageName': name
		}
		if message_id == 'missing' {
			data['install'] = ix_install_command()
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, source.importer)
			message_id: message_id
			data:       data
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return rule.modules.finish(findings)
}
