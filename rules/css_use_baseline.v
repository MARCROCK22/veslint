module rules

import css { Node, Place }
import json2
import jsregexp
import time

// Port of the `use-baseline` rule of @eslint/css 2.0.1. What it knows of each feature is in
// css_baseline_data.v.

const css_ub_messages = {
	'notBaselineProperty':       "Property '{{property}}' is not a {{availability}} available baseline feature."
	'notBaselinePropertyValue':  "Value '{{value}}' of property '{{property}}' is not a {{availability}} available baseline feature."
	'notBaselineAtRule':         "At-rule '@{{atRule}}' is not a {{availability}} available baseline feature."
	'notBaselineFunction':       "Function '{{function}}' is not a {{availability}} available baseline feature."
	'notBaselineMediaCondition': "Media condition '{{condition}}' is not a {{availability}} available baseline feature."
	'notBaselineSelector':       "Selector '{{selector}}' is not a {{availability}} available baseline feature."
	'notBaselineUnit':           "Unit '{{unit}}' is not a {{availability}} available baseline feature."
}

// CssBaseline are the statuses of the features, by their names: the index of each in css_ub_statuses.
struct CssBaseline {
	at_rules         map[string]int
	functions        map[string]int
	media_conditions map[string]int
	properties       map[string]int
	selectors        map[string]int
	units            map[string]int
	global_keywords  map[string]int
	property_values  map[string]map[string]int
	named_colors     map[string]bool
}

fn new_css_baseline() &CssBaseline {
	mut values := map[string]map[string]int{}
	for line in css_ub_property_values.split('\n') {
		property, features := line.split_once(' ') or { continue }
		values[property] = css_ub_table(features)
	}
	mut colors := map[string]bool{}
	for color in css_ub_named_colors.split(' ') {
		colors[color] = true
	}
	return &CssBaseline{
		at_rules:         css_ub_table(css_ub_at_rules)
		functions:        css_ub_table(css_ub_functions)
		media_conditions: css_ub_table(css_ub_media_conditions)
		properties:       css_ub_table(css_ub_properties)
		selectors:        css_ub_table(css_ub_selectors)
		units:            css_ub_table(css_ub_units)
		global_keywords:  css_ub_table(css_ub_global_keywords)
		property_values:  values
		named_colors:     colors
	}
}

fn css_ub_table(features string) map[string]int {
	mut out := map[string]int{}
	for feature in features.split(' ') {
		out[feature[1..]] = int(feature[0] - `a`)
	}
	return out
}

// CssUbSupports is what an `@supports` tells is supported inside it.
struct CssUbSupports {
mut:
	properties map[string]&CssUbProperty
	selectors  map[string]bool
	at_rules   map[string]bool
}

struct CssUbProperty {
mut:
	identifiers map[string]bool
	units       map[string]bool
	functions   map[string]bool
}

// CssUbCheck is the state of the rule in a file.
struct CssUbCheck {
	baseline &CssBaseline
	// supported has, by status, whether the availability the options ask for has it.
	supported        []bool
	availability     string
	at_rules         []string
	functions        []string
	media_conditions []string
	properties       []string
	selectors        []string
	units            []string
	property_values  map[string]json2.Any
mut:
	supports []CssUbSupports
}

fn (mut f CssFile) use_baseline() {
	available := css_option(f.options, 'available') or { json2.Any('widely') }
	mut check := CssUbCheck{
		baseline:         f.baseline
		supported:        css_ub_statuses.split(' ').map(css_ub_supported(it, available))
		availability:     if available is string { available } else { js_json_stringify(available) }
		at_rules:         css_list_option(f.options, 'allowAtRules')
		functions:        css_list_option(f.options, 'allowFunctions')
		media_conditions: css_list_option(f.options, 'allowMediaConditions')
		properties:       css_list_option(f.options, 'allowProperties')
		selectors:        css_list_option(f.options, 'allowSelectors')
		units:            css_list_option(f.options, 'allowUnits')
		property_values:  (css_option(f.options, 'allowPropertyValues') or {
			json2.Any(map[string]json2.Any{})
		}).as_map()
	}
	for i, step in f.steps {
		node := step.node
		if step.leaves {
			if node.kind == .atrule && node.name.to_lower_ascii() == 'supports' {
				check.supports.pop()
			}
			continue
		}
		match node.kind {
			.atrule {
				f.at(i, '01Atrule')
				name := jsregexp.lower_case(node.name)
				if check.is_missing(check.baseline.at_rules, name, check.at_rules)
					&& !check.supports.any(name in it.at_rules) {
					f.report_name(node, css_units(node.name) + 1, check.problem('notBaselineAtRule',
						'atRule', node.name))
				}
				if name == 'supports' {
					check.supports << CssUbSupports{}
				}
			}
			.condition {
				if css_ub_is_of(node.parent, .atrule_prelude, 'supports') {
					css_ub_add_supports(mut check.supports[check.supports.len - 1], node)
				} else if css_is(node.parent, .media_query) && css_is(node.parent.parent, .media_query_list)
					&& css_ub_is_of(node.parent.parent.parent, .atrule_prelude, 'media') {
					f.at(i,
						'15Atrule[name=/^media$/i] > AtrulePrelude > MediaQueryList > MediaQuery > Condition')
					f.ub_media_condition(node, check)
				}
			}
			.declaration {
				if css_in(node, .rule) {
					f.at(i, '03Rule > Block > Declaration')
					f.ub_declaration(node, check)
				}
			}
			.pseudo_class_selector, .pseudo_element_selector {
				f.at(i, '01PseudoClassSelector,PseudoElementSelector')
				name := jsregexp.lower_case(node.name)
				if check.is_missing(check.baseline.selectors, name, check.selectors)
					&& !check.supports.any(name in it.selectors) {
					colons := if node.kind == .pseudo_class_selector { 1 } else { 2 }
					f.report_name(node, css_units(node.name) + colons, check.problem('notBaselineSelector',
						'selector', node.name))
				}
			}
			.nesting_selector {
				f.at(i, '01NestingSelector')
				if check.is_missing(check.baseline.selectors, 'nesting', check.selectors)
					&& !check.supports.any('nesting' in it.selectors) {
					f.report_node(node, check.problem('notBaselineSelector', 'selector', 'nesting'))
				}
			}
			else {}
		}
	}
}

// css_ub_supported: a feature with that status is as available as the options ask for.
fn css_ub_supported(status string, available json2.Any) bool {
	level := status.all_before(':')
	year := status.all_after(':')
	if available is string {
		return level == '10' || (available != 'widely' && level == '5')
	}
	return year != '' && year.int() <= available.int()
}

// css_ub_is_of: the node is of the kind and its parent, the at-rule with that name.
fn css_ub_is_of(node &Node, kind css.Kind, at_rule string) bool {
	return css_is(node, kind) && css_is(node.parent, .atrule)
		&& node.parent.name.to_lower_ascii() == at_rule
}

// is_missing: the feature is known, not allowed by the options, and not available.
fn (c &CssUbCheck) is_missing(features map[string]int, name string, allowed []string) bool {
	status := features[name] or { return false }
	return !c.supported[status] && name !in allowed
}

fn (c &CssUbCheck) problem(message_id string, key string, name string) Finding {
	return Finding{
		message_id: message_id
		data:       {
			key:            name
			'availability': c.availability
		}
	}
}

// css_ub_add_supports adds what the condition of an `@supports` tests.
fn css_ub_add_supports(mut supports CssUbSupports, node &Node) {
	for i := 0; i < node.children.len; i++ {
		child := node.children[i]
		if child.kind == .identifier && jsregexp.lower_case(child.name) == 'not' {
			i++ // what follows is not supported
			continue
		}
		if child.kind == .supports_declaration {
			name := jsregexp.lower_case(child.first.name)
			mut property := supports.properties[name] or { &CssUbProperty{} }
			supports.properties[name] = property
			if !css_is(child.first.first, .value) {
				continue
			}
			for value in child.first.first.children {
				match value.kind {
					.identifier { property.identifiers[jsregexp.lower_case(value.name)] = true }
					.dimension { property.units[jsregexp.lower_case(value.extra)] = true }
					.function { property.functions[jsregexp.lower_case(value.name)] = true }
					else {}
				}
			}
			continue
		}
		if child.kind != .feature_function || child.first == unsafe { nil } {
			continue
		}
		match jsregexp.lower_case(child.name) {
			'selector' {
				for selector in child.first.children {
					if selector.kind == .nesting_selector {
						supports.selectors['nesting'] = true
					} else if selector.kind in [.pseudo_class_selector, .pseudo_element_selector] {
						supports.selectors[jsregexp.lower_case(selector.name)] = true
					}
				}
			}
			'at-rule' {
				supports.at_rules[jsregexp.lower_case(child.first.name)] = true
			}
			else {}
		}
	}
}

fn (mut f CssFile) ub_media_condition(node &Node, check &CssUbCheck) {
	for child in node.children {
		if child.kind != .feature || !check.is_missing(check.baseline.media_conditions,
			jsregexp.lower_case(child.name), check.media_conditions) {
			continue
		}
		place := f.locator.place(child.start)
		f.report(check.problem('notBaselineMediaCondition', 'condition', child.name), child.start, Place{place.line, place.column + 1}, Place{place.line, place.column + 1 + css_units(child.name)})
	}
}

fn (mut f CssFile) ub_declaration(node &Node, check &CssUbCheck) {
	property := jsregexp.lower_case(node.name)
	if property !in check.baseline.properties || property in check.properties {
		return
	}
	mut tested := []&CssUbProperty{} // by the `@supports` around
	for supports in check.supports {
		if entry := supports.properties[property] {
			tested << entry
		}
	}
	if tested.len == 0 && check.is_missing(check.baseline.properties, property, []string{}) {
		f.report_name(node, css_units(node.name), check.problem('notBaselineProperty', 'property',
			node.name))
		return
	}
	if !css_is(node.first, .value) {
		return
	}
	for child in node.first.children {
		match child.kind {
			.identifier {
				name := jsregexp.lower_case(child.name)
				if !tested.any(name in it.identifiers) {
					f.ub_value(node, child, property, name, check)
				}
			}
			.dimension {
				unit := jsregexp.lower_case(child.extra)
				if !tested.any(unit in it.units)
					&& check.is_missing(check.baseline.units, unit, check.units) {
					f.report_node(child, check.problem('notBaselineUnit', 'unit', child.extra))
				}
			}
			.function {
				name := jsregexp.lower_case(child.name)
				if !tested.any(name in it.functions)
					&& check.is_missing(check.baseline.functions, name, check.functions) {
					f.report_node(child, check.problem('notBaselineFunction', 'function', child.name))
				}
			}
			else {}
		}
	}
}

// ub_value checks a word of the value of a declaration.
fn (mut f CssFile) ub_value(declaration &Node, node &Node, property string, name string, check &CssUbCheck) {
	if name in check.baseline.named_colors {
		return
	}
	if allowed := check.property_values[property] {
		if allowed.as_array().any(it.str() == name) {
			return
		}
	}
	status := check.baseline.global_keywords[name] or {
		check.baseline.property_values[property][name] or { return }
	}
	if !check.supported[status] {
		f.report_node(node, Finding{
			message_id: 'notBaselinePropertyValue'
			data:       {
				'property':     declaration.name
				'value':        node.name
				'availability': check.availability
			}
		})
	}
}

// css_ub_schema is the schema of the options of the rule, which has the names of all the features and
// the current year: it is made from the tables and not kept in rule_schemas.v.
fn css_ub_schema(year int) string {
	list := fn (names string) string {
		return '{"type":"array","items":{"enum":[${css_ub_quoted(names)}]},"uniqueItems":true}'
	}
	mut own_values := map[string]string{}
	for line in css_ub_property_values.split('\n') {
		property, features := line.split_once(' ') or { continue }
		own_values[property] = features
	}
	keywords := css_ub_global_keywords.split(' ').map(it[1..])
	mut values := []string{}
	for feature in css_ub_properties.split(' ') {
		property := feature[1..]
		mut names_of := css_ub_global_keywords
		if own := own_values[property] {
			// A set: the keywords are not there twice.
			for value in own.split(' ') {
				if value[1..] !in keywords {
					names_of += ' ' + value
				}
			}
		}
		values << '"${property}":${list(names_of)}'
	}
	return '{"type":"array","items":[{"type":"object","properties":{"available":{"anyOf":[{"enum":["widely","newly"]},{"type":"integer","minimum":2000,"maximum":${year}}]},"allowAtRules":${list(css_ub_at_rules)},"allowFunctions":${list(css_ub_functions)},"allowMediaConditions":${list(css_ub_media_conditions)},"allowProperties":${list(css_ub_properties)},"allowPropertyValues":{"type":"object","properties":{${values.join(',')}},"additionalProperties":false},"allowSelectors":${list(css_ub_selectors)},"allowUnits":${list(css_ub_units)}},"additionalProperties":false}],"minItems":0,"maxItems":1}'
}

fn css_ub_quoted(features string) string {
	return features.split(' ').map('"${it[1..]}"').join(',')
}

// rule_options_schema is the text of the schema of the options of a rule.
fn rule_options_schema(name string) ?string {
	if name == css_use_baseline {
		return css_ub_schema(time.now().year)
	}
	return rule_option_schemas[name] or { return none }
}
