module main

import json2
import offsets
import rules
import svelte
import vue

// CSS files. ESLint lints a .css file with the language of @eslint/css, where its configuration gives
// it that language (`language: "css/css"`); veslint lints it with the rules of that plugin (rules/
// css_file.v) and the ones of other plugins that ESLint runs on it too (rules/css_shared.v), and without
// TypeScript. A .css file given by name is always looked at. The ones of a directory are when an
// eslint.config.* lints them in that language or a JSON configuration turns on rules that are for CSS
// alone there: a project without either is linted as if they were not there.

// other_language_extensions are those of the files that ESLint lints only in a language that is not
// JavaScript's: veslint has the one of CSS, and tells of the others.
const other_language_extensions = ['.css', '.json', '.jsonc', '.json5', '.md', '.markdown', '.html',
	'.htm', '.yml', '.yaml', '.toml']

// no_configuration_note is ESLint's message for a file that no part of the configuration is for.
const no_configuration_note = 'File ignored because no matching configuration was supplied.'

// Unlinted gathers the files that ESLint lints with the configuration and veslint does not, with a
// notice for each reason.
struct Unlinted {
mut:
	files   map[string]bool // absolute paths
	reasons map[string]bool
	notices []string
}

fn (mut u Unlinted) add(abs_path string, reason string, notice string) {
	u.files[abs_path] = true
	if reason !in u.reasons {
		u.reasons[reason] = true
		u.notices << notice
	}
}

// add_language adds a file in a language veslint does not have, `json/json` for instance.
fn (mut u Unlinted) add_language(file string, abs_path string, language string) {
	u.add(abs_path, language, if language == 'js/js' {
		'warning: ${file}: not linted: its language in the configuration is JavaScript (js/js), and veslint lints a .css file only in the language css/css'
	} else {
		'warning: veslint does not have the language ${language} of the configuration and does not lint its files (${file}, for one)'
	})
}

// add_syntax adds a .css file whose customSyntax is not only data.
fn (mut u Unlinted) add_syntax(file string, abs_path string, problem string) {
	u.add(abs_path, problem, 'warning: veslint reads `customSyntax` only as data, and ${problem}: it does not lint the files with that configuration (${file}, for one)')
}

// css_config_entry is the configuration of .css files, where the plugin of @eslint/css has the name
// `plugin`. With `every_plugin`, the active rules of the other plugins that veslint does not have are told
// of too.
fn css_config_entry(config map[string]json2.Any, path string, plugin string, every_plugin bool) !ConfigEntry {
	linter := (config['linterOptions'] or { json2.Any(map[string]json2.Any{}) }).as_map()
	section := (config['rules'] or { json2.Any(map[string]json2.Any{}) }).as_map()
	// The resolver gives the rules normalized; a JSON has them as they are written.
	mut all_rules := map[string]json2.Any{}
	for key, value in section {
		_, normalized := rules.normalized_rule_config(rules.css_rule_name(key, plugin), value)
		all_rules[key] = if every_plugin { value } else { normalized }
	}
	options, problem := rules.css_options(config['languageOptions'] or {
		json2.Any(map[string]json2.Any{})
	}, plugin) or { return error('${path}: ${err.msg()}') }
	return ConfigEntry{
		setup:                css_rule_setup(section, path, plugin, every_plugin)!
		css:                  options
		css_problem:          problem
		types:                .none
		plugin_rules:         (config['pluginRules'] or { json2.Any([]json2.Any{}) }).as_array().map(it.str())
		report_unused:        linter_severity(linter['reportUnusedDisableDirectives'] or {
			json2.Any(i64(1))
		})
		no_inline_config:     (linter['noInlineConfig'] or { json2.Any(false) }).bool()
		report_unused_inline: linter_severity(linter['reportUnusedInlineConfigs'] or {
			json2.Any(i64(0))
		})
		all_rules:            all_rules
	}
}

// css_rule_setup is rule_setup for .css files: the rules that run on them (those of @eslint/css and the
// ones of rules/css_shared.v), by the names veslint has for them.
fn css_rule_setup(section map[string]json2.Any, path string, plugin string, every_plugin bool) !RuleSetup {
	mut own := map[string]json2.Any{}
	mut ignored := []string{}
	for key, value in section {
		name := rules.css_rule_name(key, plugin)
		known := name in rules.names
		if known && rules.uncss_is_rule(name) {
			own[name] = value
			continue
		}
		severity, _ := rule_severity(key, value, path)!
		if severity > 0 && !known && (every_plugin || rules.is_css_rule(name)) {
			ignored << key
		}
	}
	setup := rule_setup(own, path)!
	return RuleSetup{
		...setup
		ignored: ignored
	}
}

// json_css_plugin is the name the plugin of @eslint/css has in a configuration in JSON that is for
// .css files too: the one of its `language`, or `css` when it turns on a rule that is for them alone.
// Empty for a configuration that is not for them.
fn json_css_plugin(config map[string]json2.Any) string {
	if language := config['language'] {
		name := language.str()
		return if name.ends_with('/css') { name.all_before_last('/') } else { '' }
	}
	section := config['rules'] or { return '' }
	if section !is map[string]json2.Any {
		return ''
	}
	for key, value in section.as_map() {
		if !rules.uncss_is_only_rule(key) {
			continue
		}
		level := if value is []json2.Any {
			value.as_array()[0] or { json2.Any('off') }
		} else {
			value
		}
		if rules.rule_severity_of(level) > 0 {
			return 'css'
		}
	}
	return ''
}

// css_files_per_worker: linting a .css file takes a millisecond or a few, and a linter has to read the
// tables of the language first.
const css_files_per_worker = 16

// CssResult is what linting some .css files gave.
struct CssResult {
mut:
	outcomes    map[int]FileOutcome
	stats       rules.Stats
	fixed_files int
	originals   []OriginalFile // the files it fixed, as they were
	// failed: the file `failed_at` failed with `error`.
	failed    bool
	failed_at int
	error     string
	thrown    bool // by a rule: ESLint stops there (rules.LintThrow)
}

// lint_css_files lints the .css files of the run, whose indexes in `files` are `indexes`, on as many
// threads as it pays (one with --fix, which writes them in their order).
fn lint_css_files(plan &LintPlan, files []RuleFile, indexes []int, cpus int) []CssResult {
	if indexes.len == 0 {
		return []CssResult{}
	}
	count := if plan.fix {
		1
	} else {
		int_max(1, int_min(cpus, indexes.len / css_files_per_worker))
	}
	if count == 1 {
		return [run_css_worker(plan, files, indexes, 0, 1)]
	}
	mut threads := []thread CssResult{cap: count}
	for number in 0 .. count {
		threads << spawn run_css_worker(plan, files, indexes, number, count)
	}
	return threads.wait()
}

// run_css_worker lints one of every `count` files, from the one `number`.
fn run_css_worker(plan &LintPlan, files []RuleFile, indexes []int, number int, count int) CssResult {
	mut result := CssResult{}
	mut linter := rules.CssLinter{}
	mut writer := new_fix_writer()
	for i := number; i < indexes.len; i += count {
		index := indexes[i]
		file := files[index]
		config := plan.lint_configs[plan.loaded.file_config[file.abs_path] or { 0 }]
		outcome, fixed := lint_css_file(mut linter, mut writer, config, file, plan.fix, plan.fixes, mut
			result.stats) or {
			result.failed = true
			result.failed_at = index
			result.thrown = err is rules.LintThrow
			result.error = if result.thrown { err.msg() } else { '${file.path}: ${err.msg()}' }
			break
		}
		result.outcomes[index] = outcome
		if fixed {
			result.fixed_files++
		}
	}
	result.originals = writer.originals
	return result
}

// lint_css_file lints a .css file: with `fix`, until its fixes are applied, as Worker.lint does. It
// also tells whether it fixed something.
fn lint_css_file(mut linter rules.CssLinter, mut writer FixWriter, config rules.LintConfig, file RuleFile, fix bool, fixes bool, mut stats rules.Stats) !(FileOutcome, bool) {
	mut src := file.src
	mut result := rules.FileLint{}
	mut pass := 0
	mut fixed_file := false
	mut previous := ''
	mut second_previous := ''
	mut warnings := ''
	mut write_failed := false
	for {
		pass++
		result = linter.lint_file(config, src, file.abs_path, mut stats)!
		if !fix || pass > max_fix_passes || result.parsing_error {
			break
		}
		fixed, output := rules.apply_fixes(src, result.findings)
		if !fixed {
			break
		}
		if pass == 1 {
			writer.keep(file.path, file.src, file.has_bom)
		}
		writer.write(file.path, if file.has_bom { offsets.utf8_bom + output } else { output }) or {
			warnings += 'error: ${file.path}: not fixed: ${err.msg()}; its problems are those of the text it has\n'
			write_failed = true
			break
		}
		fixed_file = true
		second_previous = previous
		previous = src
		src = output
		if pass > 1 && src == second_previous {
			warnings += 'warning: ${file.path}: circular fixes; stopped after ${pass} passes\n'
			pass = max_fix_passes
		}
	}
	return FileOutcome{
		report:       file_report(file.path, src, result, fixes, &vue.Document(unsafe { nil }), &svelte.Document(unsafe { nil }))
		findings:     result.findings
		warnings:     warnings
		write_failed: write_failed
	}, fixed_file
}
