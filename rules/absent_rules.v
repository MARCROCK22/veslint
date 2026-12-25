module rules

import json2
import sync

// A comment may give options to a rule veslint does not have (`/* eslint plugin/rule: [2, {…}] */`),
// and ESLint validates them like those of any other rule: this has what it needs for that of the
// metas of those rules (schema, defaultOptions and languages). The rules of the plugins of a
// configuration come from the resolver of the configurations, which has the plugins loaded
// (AbsentRules); those of ESLint and of typescript-eslint that veslint does not have, from
// absent_rule_metas (tools/gen_absent_rule_schemas.mjs).

// AbsentRules are the rules of the plugins of a configuration that veslint does not have: the JSON of an
// object with the `{ schema, defaultOptions, languages }` of each one by its id. It is read when a
// comment gives options to one of them, which hardly any file has.
@[heap]
pub struct AbsentRules {
	json string
mut:
	mutex   &sync.Mutex = sync.new_mutex()
	decoded bool
	rules   map[string]json2.Any
}

// new_absent_rules has the rules in the JSON the resolver printed ('' or an empty object without any).
pub fn new_absent_rules(json string) &AbsentRules {
	return &AbsentRules{
		json: if json == '{}' { '' } else { json }
	}
}

// absent_rules_of has the rules of a saved configuration (printed_configuration), already read.
pub fn absent_rules_of(value json2.Any) &AbsentRules {
	if value is map[string]json2.Any {
		if value.len > 0 {
			return &AbsentRules{
				json:    js_json_stringify(value)
				decoded: true
				rules:   value.as_map()
			}
		}
	}
	return new_absent_rules('')
}

// text is the JSON of the rules, '' without any.
pub fn (a &AbsentRules) text() string {
	return if isnil(a) { '' } else { a.json }
}

// meta is the meta of a rule by its id. The workers of a lint share the rules.
fn (a &AbsentRules) meta(id string) ?json2.Any {
	if a.text() == '' {
		return none
	}
	unsafe {
		mut self := a
		self.mutex.lock()
		defer {
			self.mutex.unlock()
		}
		if !self.decoded {
			self.decoded = true
			self.rules = (json2.decode[json2.Any](self.json) or { json2.Any(json2.null) }).as_map()
		}
		return self.rules[id] or { return none }
	}
}

// AbsentRule is what ESLint validates the options of a rule veslint does not have with.
struct AbsentRule {
	// schema is what getRuleOptionsSchema of ESLint's config.js makes of the meta; none for
	// `schema: false`, which takes any options.
	schema   ?json2.Any
	defaults []json2.Any // meta.defaultOptions
	// languages are the ones of the meta, when it has them.
	languages     []string
	any_languages bool = true
}

// absent_rule is the rule with that id, when what ESLint validates it with is known: a saved
// configuration (`--print-config`) of an older veslint or of ESLint does not say it.
fn (cfg &LintConfig) absent_rule(id string) ?AbsentRule {
	meta := (cfg.absent_rules.meta(id) or {
		text := absent_rule_metas[id] or { return none }
		json2.decode[json2.Any](text) or { return none }
	}).as_map()
	languages := meta['languages'] or { json2.Any(json2.null) }
	return AbsentRule{
		schema:        rule_schema_of_meta(meta)
		defaults:      (meta['defaultOptions'] or { json2.Any([]json2.Any{}) }).as_array()
		languages:     schema_strings(meta, 'languages')
		any_languages: languages !is []json2.Any
	}
}

// rule_schema_of_meta ports getRuleOptionsSchema of ESLint's config.js.
fn rule_schema_of_meta(meta map[string]json2.Any) ?json2.Any {
	none_allowed := json2.Any({
		'type':     json2.Any('array')
		'minItems': json2.Any(0)
		'maxItems': json2.Any(0)
	})
	schema := meta['schema'] or { return none_allowed }
	if schema is bool {
		return none
	}
	if schema is []json2.Any {
		if schema.len == 0 {
			return none_allowed
		}
		return json2.Any({
			'type':     json2.Any('array')
			'items':    schema
			'minItems': json2.Any(0)
			'maxItems': json2.Any(schema.len)
		})
	}
	return schema
}

// absent_rule_problem is what ESLint says of the value a comment gives a rule veslint does not have, with
// a severity other than off: what follows `is invalid:\n\t`, or '' when it takes it. As in the linter,
// a comment with only a severity has the options of the configuration, which are valid when the rule is
// on there, and the options of any other go over the default ones.
fn (cfg &LintConfig) absent_rule_problem(id string, items []json2.Any) string {
	mut configured := []json2.Any{}
	if items.len == 1 {
		if value := cfg.all_rules[id] {
			configured = if value is []json2.Any { value.as_array() } else { [value] }
			if configured.len > 0 && rule_severity_of(configured[0]) > 0 {
				return ''
			}
		}
	}
	rule := cfg.absent_rule(id) or { return '' }
	return rule.options_problem(if configured.len > 0 {
		configured[1..]
	} else {
		deep_merge_arrays(rule.defaults, items[1..])
	}, cfg)
}

// options_problem is what ESLint says, after `is invalid:\n\t`, of the options a comment gives the
// rule (validateRulesConfig and the linter, which trims it), or '' when they are valid.
fn (r &AbsentRule) options_problem(options []json2.Any, cfg &LintConfig) string {
	if schema := r.schema {
		// ajv throws when it compiles a schema with a format it does not have.
		if !schema_has_unknown_format(schema) {
			problems := js_trim(schema_problem_lines(schema, schema_fill_defaults(schema, json2.Any(options))))
			if problems != '' {
				return problems
			}
		}
	}
	if !r.supports_language(cfg.language_plugin(), cfg.language_name()) {
		return unsupported_language_problem(cfg.language_plugin() + '/' + cfg.language_name())
	}
	return ''
}

// supports_language ports doesRuleSupportLanguage of ESLint's config.js. The plugin of the language of
// CSS files has the namespace `css` besides the name the configuration gives it.
fn (r &AbsentRule) supports_language(plugin string, language string) bool {
	if r.any_languages {
		return true
	}
	namespaces := if plugin == 'js' { ['js'] } else { [plugin, 'css'] }
	for entry in r.languages {
		if entry == '*' || entry == '${plugin}/${language}' {
			return true
		}
		if !entry.contains('/') {
			continue
		}
		if entry.all_before_last('/') in namespaces && entry.all_after_last('/') in [
			'*',
			language,
		] {
			return true
		}
	}
	return false
}

// language_plugin and language_name are the two parts of the name of the language of the file.
fn (cfg &LintConfig) language_plugin() string {
	return if cfg.css.plugin == '' { 'js' } else { cfg.css.plugin }
}

fn (cfg &LintConfig) language_name() string {
	return if cfg.css.plugin == '' { 'js' } else { 'css' }
}

// unsupported_language_problem is what ESLint's linter says of a comment that turns on a rule that is
// not for the language of the file.
fn unsupported_language_problem(language string) string {
	return 'Rule does not support the language "${language}". Use a config block with "files" to apply the rule only to supported files, or disable it.'
}
