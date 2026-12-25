module rules

import css { Node }

// The numbers of a .css file, which unicorn/no-zero-fractions and unicorn/number-literal-case look at:
// port of rules/shared/css-numbers.js of eslint-plugin-unicorn 81.0.2.

// UncssNumber is a numeric token without its unit: the bytes from `start` to `start + raw.len`.
struct UncssNumber {
	raw   string
	start int
	end   int // of the token
	// merges: another token right before or after it would be one with the number if it changed.
	merges bool
}

const uncss_numeric_tokens = [css.Tok.number, .dimension, .percentage]
const uncss_merging_tokens = [css.Tok.number, .dimension, .percentage, .ident, .hash, .at_keyword]

// uncss_numbers ports getCssNumbers: the token a number, a dimension or a percentage starts with, or all
// the ones of a raw text. The tokens are the ones of the text of the parent.
fn (mut f CssFile) uncss_numbers(node &Node) []UncssNumber {
	is_raw := node.kind == .raw
	scanned := if is_raw || node.parent == unsafe { nil } { unsafe { node } } else { node.parent }
	key := i64(scanned.start) << 32 | i64(scanned.end)
	if key !in f.numbers {
		f.numbers[key] = uncss_scan_numbers(f.text(scanned), scanned.start)
	}
	numbers := f.numbers[key] or { return [] }
	if is_raw {
		return numbers.filter(it.start >= node.start && it.end <= node.end)
	}
	return numbers.filter(it.start == node.start && it.end <= node.end)
}

// uncss_scan_numbers ports scanCssNumbers.
fn uncss_scan_numbers(text string, offset int) []UncssNumber {
	mut numbers := []UncssNumber{}
	tokens := css.tokenize(text)
	for i, token in tokens {
		if token.typ !in uncss_numeric_tokens {
			continue
		}
		mut merges := i + 1 < tokens.len && tokens[i + 1].typ in uncss_merging_tokens
		if i > 0 && !merges {
			previous := tokens[i - 1]
			merges = previous.typ in uncss_merging_tokens || (previous.typ == .delim
				&& text[previous.start..previous.end] in ['.', '#', '@'])
		}
		numbers << UncssNumber{
			raw:    uncss_number_text(text[token.start..token.end])
			start:  offset + token.start
			end:    offset + token.end
			merges: merges
		}
	}
	return numbers
}

// uncss_number_text is what /^[+\-]?(?:\d*\.\d+|\d+)(?:e[+\-]?\d+)?/iv matches of a numeric token.
fn uncss_number_text(token string) string {
	mut end := if token[0] in [`+`, `-`] { 1 } else { 0 }
	for end < token.len && token[end].is_digit() {
		end++
	}
	if end + 1 < token.len && token[end] == `.` && token[end + 1].is_digit() {
		end++
		for end < token.len && token[end].is_digit() {
			end++
		}
	}
	if end < token.len && token[end] in [`e`, `E`] {
		mut digits := end + 1
		if digits < token.len && token[digits] in [`+`, `-`] {
			digits++
		}
		if digits < token.len && token[digits].is_digit() {
			for digits < token.len && token[digits].is_digit() {
				digits++
			}
			end = digits
		}
	}
	return token[..end]
}

// uncss_is_numeric: the listener of both rules is for the node.
fn uncss_is_numeric(node &Node) bool {
	return node.kind in [.number, .dimension, .percentage, .raw]
}
