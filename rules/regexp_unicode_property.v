module rules

import json2
import time

// Port of the `regexp/unicode-property` rule of eslint-plugin-regexp 3.3.3 with its options
// (generalCategory: "never" by default, "always" or "ignore"; key: "ignore" by default, "short" or
// "long"; property: one of those for every property, or an object with binary, generalCategory and
// script) and its fixes: how a unicode property (`\p{…}`) is named.

const regexp_unicode_property_messages = {
	'unnecessaryGc':    "Unnecessary '{{ gc }}=' in Unicode property."
	'missingGc':        "Missing '{{ gc }}=' in Unicode property."
	'expectedKey':      "Excepted {{ len }} key. Use '{{ key }}' instead."
	'expectedProperty': "Excepted {{ len }} {{ type }} property. Use '{{ prop }}' instead."
}

struct RxupOptions {
	general_category string = 'never'
	key              string = 'ignore'
	binary           string = 'ignore'
	gc_property      string = 'ignore'
	script           string = 'long'
}

fn rxup_options(options []json2.Any) !RxupOptions {
	o := option_object(regexp_unicode_property, options, ['generalCategory', 'key', 'property'])!
	lengths := ['short', 'long', 'ignore']
	pick := fn (value string, default_value string) string {
		return if value == '' { default_value } else { value }
	}
	general_category := pick(o.string_value('generalCategory', ['always', 'never', 'ignore'])!,
		'never')
	key := pick(o.string_value('key', lengths)!, 'ignore')
	property := o.values['property'] or {
		return RxupOptions{
			general_category: general_category
			key:              key
		}
	}
	if property is map[string]json2.Any {
		// What the object leaves out is "long".
		p := option_object(regexp_unicode_property, [json2.Any(property)], ['binary', 'generalCategory',
			'script'])!
		return RxupOptions{
			general_category: general_category
			key:              key
			binary:           pick(p.string_value('binary', lengths)!, 'long')
			gc_property:      pick(p.string_value('generalCategory', lengths)!, 'long')
			script:           pick(p.string_value('script', lengths)!, 'long')
		}
	}
	format := o.string_value('property', lengths)!
	return RxupOptions{
		general_category: general_category
		key:              key
		binary:           format
		gc_property:      format
		script:           format
	}
}

// rxup_alias is the short or the long name of a key or a value.
fn rxup_alias(m RxAliasMap, length string, name string) string {
	return if length == 'short' { rx_alias_to_short(m, name) } else { rx_alias_to_long(m, name) }
}

fn (mut c Checker) lint_regexp_unicode_property(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	options := rxup_options(c.rule_options(regexp_unicode_property))!
	mut findings := []Finding{}
	regexps := c.rx_regexps(root, abs_path)
	t := c.es_tree(root, abs_path) or { return findings }
	for re in regexps {
		if re.kind !in [.literal, .source] {
			continue
		}
		stats.checked++
		ast := &re.ast
		for event in ast.visit_events() {
			n := ast.nodes[event.node]
			if !event.enter || n.kind != .character_set || n.set_kind != .property {
				continue
			}
			raw := rx_raw(ast, event.node)
			// \p{key=value}, and not \p{L}, which regexpp reads as \p{General_Category=L}.
			key_value := raw.contains('=')
			range := rx_node_range(ast, event.node)
			offset := n.start + 3
			key_range := RxRange{offset, if key_value { offset + n.key.len } else { n.end - 1 }}
			if !n.has_value {
				if options.binary == 'ignore' {
					continue
				}
				expected := rxup_alias(.binary_property, options.binary, n.key)
				if n.key != expected {
					findings << rx_with_fix(c.rx_report(t, &re, key_range, 'expectedProperty',
						{
							'len':  options.binary
							'type': 'binary'
							'prop': expected
						}), c.rx_fix_replace_node(t, &re, range, '${raw[..2]}{${expected}}'))
				}
				continue
			}
			value := n.value_str
			is_gc := rx_alias_to_short(.category, n.key) == 'gc'
			mut handled_key := false
			if is_gc && key_value && options.general_category == 'never' {
				findings << rx_with_fix(c.rx_report(t, &re, key_range, 'unnecessaryGc', {
					'gc': n.key
				}), c.rx_fix_replace_node(t, &re, range, '${raw[..2]}{${value}}'))
				handled_key = true
			}
			if is_gc && !key_value && options.general_category == 'always' {
				missing := if options.key == 'long' { 'General_Category' } else { 'gc' }
				findings << rx_with_fix(c.rx_report(t, &re, range, 'missingGc', {
					'gc': missing
				}), c.rx_fix_replace_node(t, &re, range, '${raw[..2]}{${missing}=${value}}'))
				handled_key = true
			}
			if !handled_key && key_value && options.key != 'ignore' {
				expected := rxup_alias(.category, options.key, n.key)
				if n.key != expected {
					findings << rx_with_fix(c.rx_report(t, &re, key_range, 'expectedKey', {
						'len': options.key
						'key': expected
					}), c.rx_fix_replace_node(t, &re, range, '${raw[..2]}{${expected}=${value}}'))
				}
			}
			value_format := if is_gc { options.gc_property } else { options.script }
			if value_format == 'ignore' {
				continue
			}
			expected := rxup_alias(if is_gc { RxAliasMap.general_category } else { .script }, value_format,
				value)
			if value == expected {
				continue
			}
			prefix := if key_value { '${n.key}=' } else { '' }
			length := if value == '' { n.key.len } else { value.len }
			findings << rx_with_fix(c.rx_report(t, &re, RxRange{n.end - 1 - length, n.end - 1},
				'expectedProperty', {
					'len':  value_format
					'type': if is_gc { 'General_Category' } else { 'Script' }
					'prop': expected
				}), c.rx_fix_replace_node(t, &re, range, '${raw[..2]}{${prefix}${expected}}'))
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
