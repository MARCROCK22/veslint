module browserslist

import json2

// The value a module of JavaScript exports, when it is a literal: what the packages with a
// configuration of browserslist are (`module.exports = ['last 2 versions']`). veslint runs no
// JavaScript, so that one that computes its queries is not read.

struct LiteralReader {
	text []rune
mut:
	at int
}

// read_module is the literal of `module.exports =` or `export default`, the only statement of the
// module but `'use strict'`.
fn read_module(text string) ?json2.Any {
	mut r := LiteralReader{
		text: text.runes()
	}
	if r.peek() in [`'`, `"`] {
		r.quoted()?
		r.take(`;`)
	}
	if !r.words(['module', '.', 'exports', '=']) && !r.words(['export', 'default']) {
		return none
	}
	value := r.value()?
	r.take(`;`)
	r.peek()
	return if r.at == r.text.len { value } else { none }
}

// peek is the next character that is no space or comment, 0 at the end.
fn (mut r LiteralReader) peek() rune {
	for r.at < r.text.len {
		if is_space(r.text[r.at]) {
			r.at++
		} else if r.starts_with('//') {
			for r.at < r.text.len && r.text[r.at] != `\n` {
				r.at++
			}
		} else if r.starts_with('/*') {
			r.at += 2
			for r.at < r.text.len && !r.starts_with('*/') {
				r.at++
			}
			r.at += 2
		} else {
			return r.text[r.at]
		}
	}
	r.at = r.text.len
	return 0
}

fn (r &LiteralReader) starts_with(word string) bool {
	runes := word.runes()
	return r.at + runes.len <= r.text.len && r.text[r.at..r.at + runes.len] == runes
}

fn (mut r LiteralReader) take(c rune) bool {
	if r.peek() == c {
		r.at++
		return true
	}
	return false
}

// words reads a sequence of tokens, or nothing.
fn (mut r LiteralReader) words(tokens []string) bool {
	from := r.at
	for token in tokens {
		r.peek()
		if !r.starts_with(token) {
			r.at = from
			return false
		}
		r.at += token.len
	}
	return true
}

fn (mut r LiteralReader) value() ?json2.Any {
	c := r.peek()
	if c in [`'`, `"`, `\``] {
		return json2.Any(r.quoted()?)
	}
	if r.take(`[`) {
		mut items := []json2.Any{}
		for !r.take(`]`) {
			items << r.value()?
			if !r.take(`,`) && r.peek() != `]` {
				return none
			}
		}
		return json2.Any(items)
	}
	if r.take(`{`) {
		mut fields := map[string]json2.Any{}
		for !r.take(`}`) {
			key := if r.peek() in [`'`, `"`] { r.quoted()? } else { r.identifier()? }
			if !r.take(`:`) {
				return none
			}
			fields[key] = r.value()?
			if !r.take(`,`) && r.peek() != `}` {
				return none
			}
		}
		return json2.Any(fields)
	}
	return none
}

fn (mut r LiteralReader) identifier() ?string {
	start := r.at
	for r.at < r.text.len {
		c := r.text[r.at]
		if (c >= `a` && c <= `z`) || (c >= `A` && c <= `Z`) || (c >= `0` && c <= `9`) || c in [
			`_`,
			`$`,
		] {
			r.at++
		} else {
			break
		}
	}
	return if r.at > start { r.text[start..r.at].string() } else { none }
}

fn (mut r LiteralReader) quoted() ?string {
	quote := r.text[r.at]
	r.at++
	mut out := []rune{}
	for r.at < r.text.len && r.text[r.at] != quote {
		mut c := r.text[r.at]
		if c == `\\` {
			r.at++
			if r.at >= r.text.len {
				return none
			}
			c = r.text[r.at]
			if (c >= `a` && c <= `z`) || (c >= `0` && c <= `9`) || c in [`\n`, `\r`] {
				return none
			}
		} else if c == `\n` && quote != `\`` {
			return none
		} else if c == `$` && quote == `\`` {
			return none
		}
		out << c
		r.at++
	}
	if r.at >= r.text.len {
		return none
	}
	r.at++
	return out.string()
}
