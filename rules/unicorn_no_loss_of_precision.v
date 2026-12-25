module rules

import math

// Port of the `unicorn/no-loss-of-precision` rule of eslint-plugin-unicorn 81.0.2, for CSS (its listeners
// for JSON, TOML and SOML have no use here, and the rule is not for JavaScript).

const uncss_precision_messages = {
	'no-loss-of-precision': 'This numeric literal loses precision when represented as an IEEE 754 binary64 value.'
}

// UncssDecimal is what getDecimalRepresentation gives of a decimal number.
struct UncssDecimal {
	digits    string
	power     f64
	precision int
}

fn uncss_decimal(text string) UncssDecimal {
	lower := text.to_lower_ascii()
	mantissa := lower.all_before('e')
	exponent := if lower.contains('e') { js_atof64(lower.all_after('e')) or { 0 } } else { 0.0 }
	point := mantissa.index('.') or { -1 }
	fraction_length := if point < 0 { 0 } else { mantissa.len - point - 1 }
	significant := mantissa.replace_once('.', '').trim_left('0')
	digits := significant.trim_right('0')
	length := if point < 0 { digits.len } else { significant.len }
	return UncssDecimal{
		digits:    digits
		power:     exponent - f64(fraction_length) + f64(significant.len - digits.len)
		precision: if length == 0 { 1 } else { length }
	}
}

// uncss_loses_precision ports losesPrecision for a decimal number: `raw` is its text.
fn uncss_loses_precision(raw string) bool {
	text := if raw.len > 0 && raw[0] in [`+`, `-`] { raw[1..] } else { raw }
	written := uncss_decimal(text)
	value := js_atof64(text) or { return false }
	if value == 0 {
		return written.digits != ''
	}
	if math.is_inf(value, 0) || written.precision > 100 {
		return true
	}
	stored := uncss_decimal(stv_to_precision(value, f64(written.precision)) or { return true })
	return written.digits != stored.digits || written.power != stored.power
}

// uncss_no_loss_of_precision is the rule on a .css file.
fn (mut f CssFile) uncss_no_loss_of_precision() {
	for i, step in f.steps {
		if step.leaves || step.node.kind !in [.number, .dimension, .percentage] {
			continue
		}
		raw := if step.node.kind == .number { f.text(step.node) } else { step.node.value }
		if !uncss_loses_precision(raw) {
			continue
		}
		f.at(i, '01' + step.node.kind.type_name())
		f.report_node(step.node, Finding{
			message_id: 'no-loss-of-precision'
		})
	}
}
