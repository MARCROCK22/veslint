module rules

import css
import json2

// The part of the configuration of a .css file that is not its rules: the name of the plugin and the
// languageOptions of CSSLanguage.

// css_rule_name is the name veslint has for a rule of a configuration where the plugin of @eslint/css
// is `plugin`; empty when it is a rule of another plugin that has the name `css` there.
pub fn css_rule_name(id string, plugin string) string {
	if plugin == '' || plugin == 'css' {
		return id
	}
	if id.starts_with(plugin + '/') {
		return css_prefix + id[plugin.len + 1..]
	}
	return if is_css_rule(id) { '' } else { id }
}

// css_rule_places is rule_places for a .css file, by the names veslint has for the rules.
pub fn css_rule_places(section map[string]json2.Any, plugin string) map[string]int {
	return first_indexes(section.keys().map(css_rule_name(it, plugin)))
}

// css_syntax_parsers are the parts of a customSyntax that change css-tree's parser.
const css_syntax_parsers = ['parseContext', 'scope', 'features', 'atrule', 'pseudo', 'node', 'tokenize']

// css_options reads the languageOptions of a configuration, where `true` is what is written in the
// place of a function (CSSLanguage's normalizeLanguageOptions). The text says why veslint cannot lint
// the files with them; empty when it can.
pub fn css_options(given json2.Any, plugin string) !(CssOptions, string) {
	options := css_object(given)
	mut tolerant := false
	if value := options['tolerant'] {
		if value !is bool {
			return error('Key "languageOptions": Expected a boolean value for \'tolerant\' option.')
		}
		tolerant = value.bool()
	}
	delimiters := options['templateEngineSyntax'] or { json2.Any(json2.null) }
	openers, keys := uncss_template_delimiters(delimiters)
	value := options['customSyntax'] or {
		return CssOptions{
			plugin:           plugin
			tolerant:         tolerant
			template_openers: openers
			template_keys:    keys
		}, ''
	}
	if value !is map[string]json2.Any && value !is []json2.Any {
		return error('Key "languageOptions": Expected an object or function value for \'customSyntax\' option.')
	}
	mut reader := CssSyntaxReader{}
	syntax := reader.custom_syntax(css_object(value))
	return CssOptions{
		plugin:           plugin
		tolerant:         tolerant
		custom_syntax:    syntax
		syntax_key:       value.json_str()
		template_openers: openers
		template_keys:    keys
	}, reader.problem
}

// uncss_template_delimiters are the opening delimiters of a `templateEngineSyntax`, as
// getHtmlTemplateDelimiters of eslint-plugin-unicorn reads them, and the keys Object.keys gives for it.
fn uncss_template_delimiters(value json2.Any) ([]string, []string) {
	if value is []json2.Any {
		return value.map((it.as_map()['open'] or { json2.Any('undefined') }).str()), []string{len: value.len, init: index.str()}
	}
	if value is map[string]json2.Any {
		keys := js_object_keys(value)
		return keys, keys
	}
	return []string{}, []string{}
}

// CssSyntaxReader reads a customSyntax; `problem` is the first part of it that is not data.
struct CssSyntaxReader {
mut:
	problem string
}

fn (mut r CssSyntaxReader) custom_syntax(given map[string]json2.Any) css.CustomSyntax {
	mut syntax := css.CustomSyntax{}
	for key, value in given {
		path := 'customSyntax.${key}'
		match key {
			'generic' {
				syntax.generic = value !is json2.Null && value.json_str() !in ['false', '0', '""']
			}
			'cssWideKeywords' {
				syntax.wide_keywords = css_texts(value)
			}
			'units' {
				for name, units in css_object(value) {
					syntax.units[name] = css_texts(units)
				}
			}
			'types' {
				for name, definition in css_object(value) {
					syntax.types[name] = r.definition(definition, '${path}.${name}')
				}
			}
			'properties' {
				for name, definition in css_object(value) {
					syntax.properties[name] = r.definition(definition, '${path}.${name}')
				}
			}
			'atrules' {
				for name, atrule in css_object(value) {
					syntax.atrules[name] = r.atrule(atrule, '${path}.${name}')
				}
			}
			else {
				if key in css_syntax_parsers {
					r.find_function(value, path)
				}
			}
		}
	}
	return syntax
}

// css_object is the value as an object; empty when it is not one.
fn css_object(value json2.Any) map[string]json2.Any {
	return if value is map[string]json2.Any { value.as_map() } else { map[string]json2.Any{} }
}

// css_texts is the value as a list of texts; empty when it is not a list.
fn css_texts(value json2.Any) []string {
	return if value is []json2.Any { value.as_array().map(it.str()) } else { []string{} }
}

// definition is a definition in css-tree's language; the empty text for one that is not there.
fn (mut r CssSyntaxReader) definition(value json2.Any, path string) string {
	if value is string {
		return value
	}
	if value !is json2.Null && value.json_str() !in ['false', '0'] && r.problem == '' {
		r.problem = if value is bool { '${path} is a function' } else { '${path} is not a text' }
	}
	return ''
}

fn (mut r CssSyntaxReader) atrule(value json2.Any, path string) css.AtruleSyntax {
	if value is json2.Null || value.json_str() == 'false' {
		// css-tree leaves the list of descriptors empty for an at-rule without a definition.
		return css.AtruleSyntax{
			has_descriptors: true
		}
	}
	atrule := css_object(value)
	mut syntax := css.AtruleSyntax{
		prelude: r.definition(atrule['prelude'] or { json2.Any(json2.null) }, path + '.prelude')
	}
	for name, definition in css_object(atrule['descriptors'] or { json2.Any(json2.null) }) {
		syntax.descriptors[name] = r.definition(definition, '${path}.descriptors.${name}')
	}
	return syntax
}

// find_function looks for a function in a part of the parser.
fn (mut r CssSyntaxReader) find_function(value json2.Any, path string) {
	if r.problem != '' {
		return
	}
	if value is bool && value.bool() {
		r.problem = '${path} is a function'
		return
	}
	if value is map[string]json2.Any {
		for name, item in value {
			r.find_function(item, '${path}.${name}')
		}
	}
}
