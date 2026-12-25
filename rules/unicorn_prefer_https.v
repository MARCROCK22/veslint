module rules

import estree
import json2
import time

// Port of the `unicorn/prefer-https` rule of eslint-plugin-unicorn 81.0.2, with its fix and its option
// (`ignore`). A host that needs UTS #46 (a non-ASCII one, or with a label that starts with `xn--`) is
// mapped with NFKC and its other characters are taken for letters: whatwg_url.v does not port Punycode,
// and the rule only needs to know whether the host is valid, and what its last label is.

const unph_messages = {
	'prefer-https': 'Prefer HTTPS over HTTP.'
}

// IGNORED_IDENTIFIER_URIS.
const unph_ignored_identifier_uris = [
	'http://www.w3.org/2000/svg',
	'http://www.w3.org/1999/xhtml',
	'http://www.w3.org/1999/xlink',
	'http://www.w3.org/2000/xmlns/',
	'http://www.w3.org/XML/1998/namespace',
	'http://www.w3.org/1998/Math/MathML',
	'http://www.w3.org/2001/XInclude',
	'http://www.w3.org/2005/07/scxml',
	'http://www.w3.org/1999/XSL/Transform',
	'http://www.w3.org/1999/XSL/Format',
	'http://www.w3.org/2001/XMLSchema',
	'http://www.w3.org/2001/XMLSchema-instance',
	'http://www.w3.org/2005/xpath-functions',
	'http://www.w3.org/2005/xqt-errors',
	'http://www.w3.org/TR/2001/REC-xml-c14n-20010315',
	'http://www.w3.org/TR/2001/REC-xml-c14n-20010315#WithComments',
	'http://www.w3.org/TR/1999/REC-xpath-19991116',
	'http://www.w3.org/TR/1999/REC-xslt-19991116',
	'http://schemas.xmlsoap.org/soap/envelope/',
	'http://schemas.xmlsoap.org/soap/encoding/',
	'http://schemas.xmlsoap.org/wsdl/',
	'http://www.w3.org/2003/05/soap-envelope',
	'http://www.w3.org/2003/05/soap-encoding',
	'http://www.w3.org/2005/Atom',
	'http://purl.org/rss/1.0/',
	'http://purl.org/dc/elements/1.1/',
	'http://purl.org/dc/terms/',
	'http://schemas.microsoft.com/developer/msbuild/2003',
	'http://www.sitemaps.org/schemas/sitemap/0.9',
]

// IGNORED_URI_PATTERNS.
const unph_ignored_uri_patterns = [
	UncommentsPattern{r'^http:\/\/www\.w3\.org\/\d{4}\/(?:\d{2}\/)?(?:xmldsig(?:-more|\d+)?|xmlenc\d*|xml-exc-c14n|decrypt)#', 'v', ['http://www.w3.org/']},
	UncommentsPattern{r'^http:\/\/www\.w3\.org\/\d{4}\/(?:\d{2}\/)?(?:xmldsig-filter\d+|xml-c14n\d+)(?:#.*)?$', 'v', ['http://www.w3.org/']},
	UncommentsPattern{r'^http:\/\/www\.w3\.org\/(?:1999\/02\/22-rdf-syntax-ns|2000\/01\/rdf-schema|2001\/XMLSchema|2002\/07\/owl|2004\/02\/skos\/core|2005\/xqt-errors|ns\/(?:dcat|prov|shacl))#.*$', 'v', ['http://www.w3.org/']},
	UncommentsPattern{r'^http:\/\/www\.w3\.org\/2005\/xpath-functions(?:#.*|\/(?:array|map|math)(?:#.*)?)$', 'v', ['http://www.w3.org/']},
	UncommentsPattern{r'^http:\/\/purl\.org\/(?:rss\/1\.0|dc\/(?:elements\/1\.1|terms))\/[\w\-]+$', 'v', ['http://purl.org/']},
	UncommentsPattern{r'^http:\/\/schemas\.android\.com\/(?:apk\/(?:res\/(?:android|[A-Za-z]\w*(?:\.[A-Za-z]\w*)+)|res-auto)|aapt|tools)$', 'v', ['http://schemas.android.com/']},
	UncommentsPattern{r'^http:\/\/maven\.apache\.org\/(?:EXTENSIONS|METADATA|POM|SETTINGS|TOOLCHAINS)\/\d+(?:\.\d+)+$', 'v', ['http://maven.apache.org/']},
	UncommentsPattern{r'^http:\/\/www\.springframework\.org\/schema\/[\w\-]+(?:\/[\w\-]+)*$', 'v', ['http://www.springframework.org/']},
	UncommentsPattern{r'^http:\/\/json-schema\.org\/(?:draft-0[3-7]\/)?(?:hyper-schema|links|schema)#?$', 'v', ['http://json-schema.org/']},
]

const unph_non_public_suffixes = ['example', 'internal', 'invalid', 'local', 'localdomain', 'localhost',
	'onion', 'test']

const unph_scheme = 'http://'

// unph_scheme_error is what the rule throws with another text in its option.
const unph_scheme_error = 'String values in the `ignore` option must start with `http://`.'

// unph_text_error is what it throws with an item that is neither a text nor a RegExp.
const unph_text_error = 'value.startsWith is not a function'

// UnphUrl is a match of URL_PATTERN: the URL is text[start..end], and its authority ends at authority_end.
struct UnphUrl {
	start         int
	authority_end int
	end           int
	http          bool // the protocol is `http`, in lower case
}

fn unph_options(options []json2.Any) !OptionObject {
	o := option_object(unicorn_prefer_https, options, ['ignore'])!
	for item in (o.values['ignore'] or { return o }).as_array() {
		if item is string {
			if !item.starts_with(unph_scheme) {
				return error(unph_scheme_error)
			}
		} else if !unc_is_pattern(item) {
			return error(unph_text_error)
		}
	}
	return o
}

// unph_is_word: the character is in `[\w+\-.]` with the flags `iu`.
fn unph_is_word(r rune) bool {
	return (r < 0x80 && uncomments_is_word(u8(r))) || r in [`+`, `-`, `.`, `\u017f`, `\u212a`]
}

// unph_protocol_start is where the protocol before the `://` at `at` starts, -1 for another one.
fn unph_protocol_start(text string, at int) int {
	mut start := uncomments_word_back(text, at, 'http')
	if start < 0 {
		start = uncomments_word_back(text, at, 'https')
	}
	if start < 0 && at >= 2 && text[at - 2..at] == '\u017f' {
		start = uncomments_word_back(text, at - 2, 'http')
	}
	if start < 0 {
		return -1
	}
	before, len := uncomments_char_before(text, start)
	return if len > 0 && unph_is_word(before) { -1 } else { start }
}

// unph_urls are the matches of URL_PATTERN.
fn unph_urls(text string) []UnphUrl {
	mut urls := []UnphUrl{}
	mut from := 0
	for {
		at := text.index_after('://', from) or { break }
		start := unph_protocol_start(text, at)
		if start < 0 || start < from {
			from = at + 1
			continue
		}
		mut authority_end := at + 3
		for {
			r, len := uncomments_char_at(text, authority_end)
			// [^\s!"#'(),/;<>?\\\]`{}]
			if len == 0 || is_js_space(r) || r in [`!`, `"`, `#`, `'`, `(`, `)`, `,`, `/`, `;`,
				`<`, `>`, `?`, `\\`, `]`, `\``, `{`, `}`] {
				break
			}
			authority_end += len
		}
		if authority_end == at + 3 {
			from = at + 1
			continue
		}
		mut end := authority_end
		for {
			r, len := uncomments_char_at(text, end)
			// [^\s!"'(),;<>\\\]`{}]
			if len == 0 || is_js_space(r) || r in [`!`, `"`, `'`, `(`, `)`, `,`, `;`, `<`, `>`,
				`\\`, `]`, `\``, `{`, `}`] {
				break
			}
			end += len
		}
		urls << UnphUrl{
			start:         start
			authority_end: authority_end
			end:           end
			http:          text[start..at] == 'http'
		}
		from = end
	}
	return urls
}

// unph_mapped_host is the host of an authority in ASCII when it needs UTS #46: with the characters NFKC
// gives (the full-width ones, the ideographic full stops), and a letter for any other. None when it has
// one that UTS #46 does not allow.
fn unph_mapped_host(host string) ?string {
	mut bytes := []u8{cap: host.len}
	for i := 0; i < host.len; i++ {
		if host[i] == `%` && i + 2 < host.len && wu_is_hex(host[i + 1]) && wu_is_hex(host[i + 2]) {
			bytes << u8(wu_hex_value(host[i + 1]) * 16 + wu_hex_value(host[i + 2]))
			i += 2
		} else {
			bytes << host[i]
		}
	}
	normalized := utf16_to_string(js_normalize(utf16_units(bytes.bytestr()), 'NFKC'))
	mut out := ''
	for r in normalized.runes() {
		if r in [`\u00ad`, `\u200b`, `\u2060`, `\ufeff`] || (r >= 0xfe00 && r <= 0xfe0f) {
			// Ignored.
			continue
		}
		if r == 0x3002 {
			out += '.'
			continue
		}
		if (r >= 0x80 && r < 0xa0) || (r >= 0xd800 && r < 0xf900) || (r >= 0xfff0 && r <= 0xffff)
			|| (r >= 0x2000 && r <= 0x206f) || r >= 0xe0000 {
			return none
		}
		out += if r < 0x80 { r.str() } else { 'a' }
	}
	// Not the prefix of Punycode.
	return out.to_lower_ascii().split('.').map(if it.starts_with('xn--') {
		'xnaa' + it[4..]
	} else {
		it
	}).join('.')
}

// unph_hostname ports getHostname: `new URL('http://' + authority).hostname`, none for an invalid one.
fn unph_hostname(authority string) ?string {
	mut failure := ''
	url := wu_parse(unph_scheme + authority, false, WuUrl{}) or {
		failure = err.msg()
		WuUrl{}
	}
	if failure == '' {
		return url.host
	}
	if failure != wu_unsupported {
		return none
	}
	host_start := (authority.last_index('@') or { -1 }) + 1
	host_end := authority.index_after(':', host_start) or { authority.len }
	host := unph_mapped_host(authority[host_start..host_end])?
	mapped := wu_parse(unph_scheme + host + authority[host_end..], false, WuUrl{}) or { return none }
	return mapped.host
}

// unph_should_report ports shouldReport: the host is valid and has a public top-level domain.
fn unph_should_report(authority string) bool {
	hostname := (unph_hostname(authority) or { return false }).trim_right('.')
	dot := hostname.last_index('.') or { return false }
	tld := hostname[dot + 1..]
	return tld.bytes().any(it.is_letter()) && tld !in unph_non_public_suffixes
}

// unph_xmlns_start is where the `xmlns` that ends at `end` starts (with the flags `iv`), -1 without it or
// after a character that makes it a part of another name.
fn unph_xmlns_start(text string, end int) int {
	start := if end >= 2 && text[end - 2..end] == '\u017f' {
		uncomments_word_back(text, end - 2, 'xmln')
	} else {
		uncomments_word_back(text, end, 'xmlns')
	}
	if start < 0 {
		return -1
	}
	before, len := uncomments_char_before(text, start)
	return if len > 0 && (unb_is_id_continue(before) || before in [`#`, `-`, `.`, `:`]) {
		-1
	} else {
		start
	}
}

// unph_is_xml_namespace_value ports isXmlNamespaceValue: what is before the URL is `xmlns="`, or
// `xmlns:name="`.
fn unph_is_xml_namespace_value(text string, start int) bool {
	mut at := start
	if at > 0 && text[at - 1] in [`"`, `'`] {
		at--
		if at > 0 && text[at - 1] == `\\` {
			at--
		}
	}
	at = uncomments_skip_space_back(text, at)
	if at == 0 || text[at - 1] != `=` {
		return false
	}
	at = uncomments_skip_space_back(text, at - 1)
	if unph_xmlns_start(text, at) >= 0 {
		return true
	}
	name_end := at
	for {
		r, len := uncomments_char_before(text, at)
		if len == 0 || r == `$` || !(unb_is_id_continue(r) || r in [`-`, `.`]) {
			break
		}
		at -= len
	}
	return at < name_end && at > 0 && text[at - 1] == `:` && unph_xmlns_start(text, at - 1) >= 0
}

// unph_continues_userinfo is USERINFO_CONTINUATION at an offset:
// /(?:[\w!$&'()*+,\-.:;=~]|%[\da-f]{2})*@/iuy.
fn unph_continues_userinfo(text string, from int) bool {
	mut at := from
	for {
		r, len := uncomments_char_at(text, at)
		if len == 0 {
			return false
		}
		if r == `@` {
			return true
		}
		if r == `%` {
			if at + 2 >= text.len || !wu_is_hex(text[at + 1]) || !wu_is_hex(text[at + 2]) {
				return false
			}
			at += 3
			continue
		}
		if !unph_is_word(r) && r !in [`!`, `$`, `&`, `'`, `(`, `)`, `*`, `,`, `:`, `;`, `=`, `~`] {
			return false
		}
		at += len
	}
	return false
}

// uncss_can_continue_port is what canContinuePort asks of the text alone.
fn uncss_can_continue_port(text string, end int, closes_node bool) bool {
	return (!closes_node && unph_continues_userinfo(text, end))
		|| (end < text.len && text[end] in [`\t`, `\n`, `\r`, `\\`, `{`])
}

// unph_can_continue_port ports canContinuePort.
fn unph_can_continue_port(t &estree.EsTree, text string, end int) bool {
	next := if end < text.len { text[end] } else { u8(0) }
	is_quote := next in [`"`, `'`, `\``]
	node := if is_quote { sty_node_by_range_index(t, end - 1) } else { -1 }
	closes_node := node >= 0 && t.nodes[node].end == end + 1
	if uncss_can_continue_port(text, end, closes_node) {
		return true
	}
	if node < 0 {
		return false
	}
	expression := if t.typ(node) == .template_element { t.nodes[node].parent } else { node }
	if expression < 0 {
		return false
	}
	fragment := un_outermost_ts_expression(t, expression)
	parent := t.nodes[fragment].parent
	if !un_is_type(t, parent, .binary_expression) || (t.string_of(parent, .operator) or { '' }) != '+' {
		return false
	}
	if (t.node(parent, .left) or { -1 }) != fragment {
		return true
	}
	right := t.node(parent, .right) or { return true }
	suffix := un_static_string_value(t, un_unwrap_ts_expression(t, right)) or { return true }
	return suffix == '' || suffix[0] !in [`/`, `?`, `#`]
}

// uncss_reported_urls are the URLs of a text that the rule reports.
fn (mut c Checker) uncss_reported_urls(text string, options []json2.Any) ![]UnphUrl {
	o := unph_options(options)!
	mut urls := []UnphUrl{}
	mut ignored_urls := []string{}
	mut ignored_patterns := []UncRegexp{}
	for item in (o.values['ignore'] or { json2.Any([]json2.Any{}) }).as_array() {
		if item is string {
			ignored_urls << item
		} else {
			ignored_patterns << c.unc_option_regexp(item)!
		}
	}
	for match_ in unph_urls(text) {
		if !match_.http {
			continue
		}
		start := match_.start
		url := text[start..match_.end]
		if url in unph_ignored_identifier_uris
			|| c.uncomments_test_any(unph_ignored_uri_patterns, url)! || url in ignored_urls
			|| unc_matches_any_regexp(url, ignored_patterns)
			|| unph_is_xml_namespace_value(text, start)
			|| !unph_should_report(text[start + unph_scheme.len..match_.authority_end]) {
			continue
		}
		urls << match_
	}
	return urls
}

// uncss_https_authority is the authority without an explicit HTTP default port, which is equivalent to an
// omitted one: `authority.replace(/:0*80$/u, '')`.
fn uncss_https_authority(authority string) string {
	if authority.ends_with('80') {
		without_port := authority[..authority.len - 2].trim_right('0')
		if without_port.ends_with(':') {
			return without_port[..without_port.len - 1]
		}
	}
	return authority
}

// uncss_https_fix is the fix of a URL whose port is kept or not.
fn uncss_https_fix(url UnphUrl, https_authority string, keeps_port bool) Fix {
	return if keeps_port {
		fix_replace_range(url.start, url.start + 4, 'https')
	} else {
		fix_replace_range(url.start, url.authority_end, 'https://' + https_authority)
	}
}

// uncss_prefer_https is the rule on a .css file.
fn (mut f CssFile) uncss_prefer_https() ! {
	mut c := f.checker
	f.uncss_on_root()
	for url in c.uncss_reported_urls(f.src, f.options)! {
		authority := f.src[url.start + unph_scheme.len..url.authority_end]
		https_authority := uncss_https_authority(authority)
		keeps_port := https_authority == authority
			|| uncss_can_continue_port(f.src, url.authority_end, false)
		f.uncss_report_indexes(url.start, url.authority_end, Finding{
			message_id: 'prefer-https'
			has_fix:    true
			fix:        uncss_https_fix(url, https_authority, keeps_port)
		})
	}
}

fn (mut c Checker) lint_unicorn_prefer_https(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	text := c.file_text()
	for url in c.uncss_reported_urls(text, c.rule_options(unicorn_prefer_https))! {
		stats.checked++
		authority := text[url.start + unph_scheme.len..url.authority_end]
		https_authority := uncss_https_authority(authority)
		mut keeps_port := https_authority == authority
		if !keeps_port {
			tree := c.es_tree(root, abs_path) or { return findings }
			keeps_port = unph_can_continue_port(c.file_tree(tree), text, url.authority_end)
		}
		findings << Finding{
			stmt:       c.position_range(url.start, url.authority_end)
			message_id: 'prefer-https'
			text_loc:   true
			has_fix:    true
			fix:        uncss_https_fix(url, https_authority, keeps_port)
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
