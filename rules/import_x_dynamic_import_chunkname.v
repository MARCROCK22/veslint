module rules

import estree
import json2
import jsregexp
import time

// Port of the `import-x/dynamic-import-chunkname` rule of eslint-plugin-import-x 4.20.4, with its
// options.

const ix_dynamic_import_chunkname_messages = {
	'leadingComment':              'dynamic imports require a leading comment with the webpack chunkname'
	'blockComment':                'dynamic imports require a /* foo */ style comment, not a // foo comment'
	'paddedSpaces':                'dynamic imports require a block comment padded with spaces - /* foo */'
	'webpackComment':              'dynamic imports require a "webpack" comment with valid syntax'
	'chunknameFormat':             'dynamic imports require a leading comment in the form /* {{format}} */'
	'webpackEagerModeNoChunkName': 'dynamic imports using eager mode do not need a webpackChunkName'
	'webpackRemoveEagerMode':      'Remove webpackMode'
	'webpackRemoveChunkName':      'Remove webpackChunkName'
}

struct IxChunkname {
	import_functions []string
	allow_empty      bool
	format           string
}

fn ix_dynamic_import_chunkname_options(options []json2.Any) !IxChunkname {
	o := option_object(import_x_dynamic_import_chunkname, options, ['importFunctions', 'allowEmpty',
		'webpackChunknameFormat'])!
	mut format := '([0-9a-zA-Z-_/.]|\\[(request|index)\\])+'
	if value := o.values['webpackChunknameFormat'] {
		if value is string {
			format = value
		} else {
			return error('option `webpackChunknameFormat` of `${import_x_dynamic_import_chunkname}` must be a text')
		}
	}
	return IxChunkname{
		import_functions: o.string_list('importFunctions')!
		allow_empty:      o.bool_value('allowEmpty')!
		format:           'webpackChunkName: ["\']${format}["\'],?'
	}
}

const ix_padded_comment = '^ (\\S[\\S\\s]+\\S) $'
const ix_webpack_comment = '^( (((webpackChunkName|webpackFetchPriority): .+)|((webpackPrefetch|webpackPreload): (true|false|-?\\d+))|(webpackIgnore: (true|false))|((webpackInclude|webpackExclude): \\/.+\\/)|(webpackMode: ["\'](lazy|lazy-once|eager|weak)["\'])|(webpackExports: (["\'][\\w$]+["\']|\\[(["\'][\\w$]+["\'], *)*["\'][\\w$]+["\']\\]))),?)+ $'
const ix_eager_mode = 'webpackMode: ["\']eager["\'],?'

// IxObjectText reads the text of a comment as webpack does, as the properties of an object: what
// `vm.runInNewContext('(function() {return {' + text + '}})()')` takes without throwing. It knows the
// literals, the names of the language's own globals, arrays, objects, groups and operators; anything
// else (a call, a member, a function) is an error, as it would be without the variables of the file.
struct IxObjectText {
	src []rune
mut:
	at int
}

const ix_globals = ['undefined', 'NaN', 'Infinity', 'globalThis', 'this', 'null', 'true', 'false',
	'Object', 'Array', 'String', 'Number', 'Boolean', 'Symbol', 'Function', 'Date', 'RegExp', 'Map',
	'Set', 'Promise', 'Math', 'JSON', 'Error', 'arguments']

// ix_is_object_text tells whether the text is that of an object's properties.
fn ix_is_object_text(text string) bool {
	mut p := IxObjectText{
		src: (text + '}').runes()
	}
	return p.object() && p.at == p.src.len
}

fn (mut p IxObjectText) skip() bool {
	for p.at < p.src.len {
		if is_js_space(p.src[p.at]) {
			p.at++
			continue
		}
		if p.src[p.at] == `/` && p.at + 1 < p.src.len && p.src[p.at + 1] == `/` {
			// It ends at the line; without another one, it takes the end of the object.
			for p.at < p.src.len && p.src[p.at] !in [`\n`, `\r`] {
				p.at++
			}
			continue
		}
		break
	}
	return p.at < p.src.len
}

// take skips a character if it is the next one.
fn (mut p IxObjectText) take(c rune) bool {
	if p.skip() && p.src[p.at] == c {
		p.at++
		return true
	}
	return false
}

fn (mut p IxObjectText) name() string {
	start := p.at
	for p.at < p.src.len && (p.src[p.at] in [`_`, `$`] || p.src[p.at] > 0x7f
		|| u8(p.src[p.at]).is_alnum()) && !is_js_space(p.src[p.at]) {
		p.at++
	}
	return p.src[start..p.at].string()
}

// object reads the properties and the `}` after them.
fn (mut p IxObjectText) object() bool {
	for {
		if p.take(`}`) {
			return true
		}
		if !p.skip() {
			return false
		}
		c := p.src[p.at]
		if c in [`"`, `'`] {
			if !p.text(c) || !p.take(`:`) || !p.expression() {
				return false
			}
		} else if c == `[` {
			p.at++
			if !p.expression() || !p.take(`]`) || !p.take(`:`) || !p.expression() {
				return false
			}
		} else {
			name := p.name()
			if name == '' {
				return false
			}
			if p.take(`:`) {
				if !p.expression() {
					return false
				}
			} else if name[0].is_digit() || name !in ix_globals || name in ['this', 'null', 'true',
				'false'] {
				return false
			}
		}
		if p.take(`}`) {
			return true
		}
		if !p.take(`,`) {
			return false
		}
	}
	return false
}

// text reads a string that starts with the quote `c`.
fn (mut p IxObjectText) text(c rune) bool {
	p.at++
	for p.at < p.src.len {
		r := p.src[p.at]
		p.at++
		if r == `\\` {
			p.at++
		} else if r == c {
			return true
		} else if r in [`\n`, `\r`] && c != `\`` {
			return false
		} else if r == `$` && c == `\`` && p.at < p.src.len && p.src[p.at] == `{` {
			p.at++
			if !p.expression() || !p.take(`}`) {
				return false
			}
		}
	}
	return false
}

// regex reads a regular expression.
fn (mut p IxObjectText) regex() bool {
	p.at++
	start := p.at
	mut in_class := false
	for p.at < p.src.len {
		r := p.src[p.at]
		if r in [`\n`, `\r`] {
			return false
		}
		if r == `\\` {
			p.at += 2
			continue
		}
		if r == `[` {
			in_class = true
		} else if r == `]` {
			in_class = false
		} else if r == `/` && !in_class {
			source := p.src[start..p.at].string()
			p.at++
			flags := p.name()
			jsregexp.regexp_new(utf16_units(source), flags) or { return false }
			return true
		}
		p.at++
	}
	return false
}

// expression reads a value and the operators after it.
fn (mut p IxObjectText) expression() bool {
	for {
		if !p.value() {
			return false
		}
		if !p.skip() {
			return true
		}
		mut found := false
		for operator in ['===', '!==', '>>>', '**', '&&', '||', '??', '==', '!=', '<=', '>=', '<<',
			'>>', '+', '-', '*', '/', '%', '<', '>', '&', '|', '^'] {
			end := p.at + operator.len
			if end <= p.src.len && p.src[p.at..end].string() == operator {
				p.at = end
				found = true
				break
			}
		}
		if found {
			continue
		}
		if p.src[p.at] == `?` {
			p.at++
			if !p.expression() || !p.take(`:`) {
				return false
			}
			continue
		}
		return true
	}
	return false
}

fn (mut p IxObjectText) value() bool {
	if !p.skip() {
		return false
	}
	c := p.src[p.at]
	if c in [`"`, `'`, `\``] {
		return p.text(c)
	}
	if c == `/` {
		return p.regex()
	}
	if c in [`-`, `+`, `!`, `~`] {
		p.at++
		return p.value()
	}
	if c == `(` {
		p.at++
		return p.expression() && p.take(`)`)
	}
	if c == `{` {
		p.at++
		return p.object()
	}
	if c == `[` {
		p.at++
		for {
			if p.take(`]`) {
				return true
			}
			if p.take(`,`) {
				continue
			}
			if !p.expression() {
				return false
			}
			if p.take(`]`) {
				return true
			}
			if !p.take(`,`) {
				return false
			}
		}
	}
	mut name := p.name()
	if name == 'void' || name == 'typeof' {
		return p.value()
	}
	if (name != '' && name[0].is_digit()) || (name == '' && c == `.`) {
		// A number, with its decimals and its exponent.
		if p.at < p.src.len && p.src[p.at] == `.` {
			p.at++
			name += '.' + p.name()
		}
		if name.ends_with('e') && !name.starts_with('0x') && p.at < p.src.len
			&& p.src[p.at] in [`-`, `+`] {
			p.at++
			name += '-' + p.name()
		}
		_ := js_number_string(name) or { return false }
		return true
	}
	return name in ix_globals
}

// ix_without ports `text.replace(regex, '').trim().replace(/,$/, '')`.
fn ix_without(regex &jsregexp.JsRegex, text string) string {
	units := utf16_units(text)
	found, start, end, _ := regex.exec(units, 0) or { false, 0, 0, []int{} }
	mut rest := units.clone()
	if found {
		rest = units[..start].clone()
		rest << units[end..]
	}
	return js_trim(utf16_to_string(rest)).trim_string_right(',')
}

// ix_remove_comment ports removeCommentsAndLeadingSpaces: from the token or the comment before it.
fn ix_remove_comment(tokens &SourceTokens, comment SourceToken) Fix {
	if before := tokens.before(comment.start, true) {
		return fix_remove_range(before.end, comment.end)
	}
	return fix_remove_range(comment.start, comment.end)
}

fn (mut c Checker) lint_import_x_dynamic_import_chunkname(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	o := ix_dynamic_import_chunkname_options(c.rule_options(import_x_dynamic_import_chunkname))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		if !t.visits(node) {
			continue
		}
		mut argument := -1
		if t.typ(node) == .import_expression {
			argument = prm_child(t, node, .source)
		} else if o.import_functions.len > 0 && t.typ(node) == .call_expression {
			name := prm_name(t, prm_child(t, node, .callee))
			args := t.list(node, .arguments) or { continue }
			if name != '' && name in o.import_functions && args.len > 0 {
				argument = args[0]
			}
		}
		if argument < 0 {
			continue
		}
		stats.checked++
		findings << c.ix_check_chunkname(t, node, argument, &o)!
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// ix_check_chunkname ports run.
fn (mut c Checker) ix_check_chunkname(t &estree.EsTree, node int, argument int, o &IxChunkname) ![]Finding {
	place := c.es_tree_position(t, node)
	tokens := c.un_tokens(t)
	comments := tokens.comments_before(t.nodes[argument].start)
	if comments.len == 0 {
		return if o.allow_empty {
			[]Finding{}
		} else {
			[Finding{
				stmt:       place
				message_id: 'leadingComment'
			}]
		}
	}
	chunk_name := c.cached_js_regex(o.format, '')!
	eager := c.cached_js_regex(ix_eager_mode, '')!
	padded := c.cached_js_regex(ix_padded_comment, '')!
	webpack := c.cached_js_regex(ix_webpack_comment, '')!
	mut has_name := false
	mut has_eager := false
	mut values := []string{}
	for comment in comments {
		if comment.kind != .block_comment {
			return [Finding{
				stmt:       place
				message_id: 'blockComment'
			}]
		}
		value := c.src[comment.start + 2..comment.end - 2]
		values << value
		units := utf16_units(value)
		if !(padded.test(units)!) {
			return [Finding{
				stmt:       place
				message_id: 'paddedSpaces'
			}]
		}
		if !ix_is_object_text(value) || !(webpack.test(units)!) {
			return [Finding{
				stmt:       place
				message_id: 'webpackComment'
			}]
		}
		has_eager = has_eager || eager.test(units)!
		has_name = has_name || chunk_name.test(units)!
	}
	if has_name && has_eager {
		mut suggestions := []Suggestion{}
		for id, regex in {
			'webpackRemoveChunkName': chunk_name
			'webpackRemoveEagerMode': eager
		} {
			for i, comment in comments {
				if !(regex.test(utf16_units(values[i]))!) {
					continue
				}
				rest := ix_without(&regex, values[i])
				_, suggestion := c.suggestion(id, map[string]string{}, [
					if rest == '' {
						ix_remove_comment(tokens, comment)
					} else {
						fix_replace_range(comment.start, comment.end, '/* ${rest} */')
					},
				])!
				suggestions << suggestion
				break
			}
		}
		return [
			Finding{
				stmt:        place
				message_id:  'webpackEagerModeNoChunkName'
				suggestions: suggestions
			},
		]
	}
	if !has_name && !has_eager && !o.allow_empty {
		return [
			Finding{
				stmt:       place
				message_id: 'chunknameFormat'
				data:       {
					'format': o.format
				}
			},
		]
	}
	return []Finding{}
}
