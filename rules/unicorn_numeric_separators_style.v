module rules

import json2
import math
import time

// Port of the `unicorn/numeric-separators-style` rule of eslint-plugin-unicorn 81.0.2, with its
// options and its fix, for JavaScript numbers (its SOML and TOML handlers are for other languages).

const untxns_messages = {
	'numeric-separators-style': 'Invalid group length in numeric value.'
}

const untxns_format_keys = ['onlyIfContainsSeparator', 'minimumDigits', 'groupLength']

// UntxnsFormat is how the digits of a type of number are grouped. A fraction_group_length of 0 is the
// default `Infinity`: no groups.
struct UntxnsFormat {
	only_if_contains_separator bool
	minimum_digits             int
	group_length               int
	fraction_group_length      int
}

struct UntxnsOptions {
	binary      UntxnsFormat
	octal       UntxnsFormat
	hexadecimal UntxnsFormat
	number      UntxnsFormat
}

// untxns_format reads the format of a type of number over its default digits; its
// `onlyIfContainsSeparator` goes over the one of the rule.
fn untxns_format(o OptionObject, key string, only_if_contains_separator bool, minimum_digits int, group_length int) !UntxnsFormat {
	mut known := untxns_format_keys.clone()
	if key == 'number' {
		known << 'fractionGroupLength'
	}
	value := o.values[key] or { json2.Any(map[string]json2.Any{}) }
	format := option_object(unicorn_numeric_separators_style, [value], known)!
	integer := fn [format] (name string, default_value int, minimum int) !int {
		written := format.values[name] or { return default_value }
		number := json_number(written)
		if json_kind(written) != .number || number < minimum || number != math.floor(number) {
			return error('option `${name}` of `${unicorn_numeric_separators_style}` must be an integer, ${minimum} or more')
		}
		// No number has that many digits: a larger length groups the same.
		return if number > 0x3fffffff { 0x3fffffff } else { int(number) }
	}
	return UntxnsFormat{
		only_if_contains_separator: if 'onlyIfContainsSeparator' in format.values {
			format.bool_value('onlyIfContainsSeparator')!
		} else {
			only_if_contains_separator
		}
		minimum_digits:             integer('minimumDigits', minimum_digits, 0)!
		group_length:               integer('groupLength', group_length, 1)!
		fraction_group_length:      integer('fractionGroupLength', 0, 1)!
	}
}

fn untxns_options(options []json2.Any) !UntxnsOptions {
	o := option_object(unicorn_numeric_separators_style, options, [
		'onlyIfContainsSeparator',
		'binary',
		'octal',
		'hexadecimal',
		'number',
	])!
	only := o.bool_value('onlyIfContainsSeparator')!
	return UntxnsOptions{
		binary:      untxns_format(o, 'binary', only, 0, 4)!
		octal:       untxns_format(o, 'octal', only, 0, 4)!
		hexadecimal: untxns_format(o, 'hexadecimal', only, 0, 2)!
		number:      untxns_format(o, 'number', only, 5, 3)!
	}
}

// untxns_add_separator ports addSeparator: the digits in groups of `group_length` (0 for a single
// one), counted from the left or from the right.
fn untxns_add_separator(value string, minimum_digits int, group_length int, from_left bool) string {
	if value.len < minimum_digits || group_length == 0 {
		return value
	}
	mut parts := []string{}
	mut start := 0
	mut end := if from_left { group_length } else { value.len % group_length }
	if end == 0 {
		end = group_length
	}
	for start < value.len {
		stop := if end < value.len { end } else { value.len }
		parts << value[start..stop]
		start = stop
		end = stop + group_length
	}
	return parts.join('_')
}

// untxns_format_number ports format for a number without a prefix: its integer and fractional parts,
// and its exponent.
fn untxns_format_number(value string, format UntxnsFormat) string {
	exponent := value.index_any('eE')
	number := if exponent < 0 { value } else { value[..exponent] }
	mut tail := ''
	if exponent >= 0 {
		has_sign := untext_at(value, exponent + 1) in [`+`, `-`]
		power := if has_sign { exponent + 2 } else { exponent + 1 }
		tail = value[exponent..power] +
			untxns_add_separator(value[power..], format.minimum_digits, format.group_length, false)
	}
	dot := number.index_u8(`.`)
	if dot < 0 {
		return untxns_add_separator(number, format.minimum_digits, format.group_length, false) +
			tail
	}
	return untxns_add_separator(number[..dot], format.minimum_digits, format.group_length, false) +
		'.' +
		untxns_add_separator(number[dot + 1..], format.minimum_digits, format.fraction_group_length, true) +
		tail
}

// untxns_is_legacy_octal ports isLegacyOctal for the raw text of a number: `/^0\d+$/`.
fn untxns_is_legacy_octal(raw string) bool {
	return raw.len > 1 && raw[0] == `0` && raw.bytes().all(it.is_digit())
}

fn (mut c Checker) lint_unicorn_numeric_separators_style(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	o := untxns_options(c.rule_options(unicorn_numeric_separators_style))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .literal {
			continue
		}
		stats.checked++
		is_bigint := unb_is_bigint_literal(t, node)
		raw := un_raw(t, node)
		if !is_bigint && (!unc_is_numeric_literal(t, node) || untxns_is_legacy_octal(raw)) {
			continue
		}
		number := (if is_bigint { raw[..raw.len - 1] } else { raw }).replace('_', '')
		second := untext_at(number, 1)
		has_prefix := untext_at(number, 0) == `0` && second in [`b`, `B`, `o`, `O`, `x`, `X`]
		format := if !has_prefix {
			o.number
		} else if second in [`b`, `B`] {
			o.binary
		} else if second in [`o`, `O`] {
			o.octal
		} else {
			o.hexadecimal
		}
		if format.only_if_contains_separator && !raw.contains_u8(`_`) {
			continue
		}
		mut formatted := if has_prefix {
			number[..2] +
				untxns_add_separator(number[2..], format.minimum_digits, format.group_length, false)
		} else {
			untxns_format_number(number, format)
		}
		if is_bigint {
			formatted += 'n'
		}
		if formatted != raw {
			findings << Finding{
				stmt:       c.es_tree_position(t, node)
				message_id: 'numeric-separators-style'
				has_fix:    true
				fix:        fix_replace_range(t.nodes[node].start, t.nodes[node].end, formatted)
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
