module rules

import json2
import jsregexp
import time

// Port of the `unicorn/comment-content` rule of eslint-plugin-unicorn 81.0.2, with its fix, for JavaScript
// and for CSS. A comment is
// an array of UTF-16 units here, as in the original, and what the rule does not look at is masked in a
// copy of it, unit by unit.

const uncoco_messages = {
	'comment-content': 'Prefer `{{replacement}}` over `{{value}}`.'
}

const uncoco_mask = rune(0xffff)

// The defaultReplacements: a pattern and its replacement. Only the first two are case-sensitive.
const uncoco_defaults = [
	[r'\bapplication\b(?!/)', 'app'],
	[r'\bapplications\b', 'apps'],
	[r'\bapi\b', 'API'],
	[r'\bascii\b', 'ASCII'],
	[r'\bast\b', 'AST'],
	[r'\bavif\b', 'AVIF'],
	[r'\baws\b', 'AWS'],
	[r'\bazure\b', 'Azure'],
	[r'\bbitcoin\b', 'Bitcoin'],
	[r'\bbom\b', 'BOM'],
	[r'\bcd\b', 'CD'],
	[r'\bcdn\b', 'CDN'],
	[r'\bci\b', 'CI'],
	[r'\bcjs\b', 'CJS'],
	[r'\bcli\b', 'CLI'],
	[r'\bcors\b', 'CORS'],
	[r'\bcpu\b', 'CPU'],
	[r'\bcrud\b', 'CRUD'],
	[r'\bcsrf\b', 'CSRF'],
	[r'\bcsv\b', 'CSV'],
	[r'\bcss\b', 'CSS'],
	[r'\bdeno\b', 'Deno'],
	[r'\bdevops\b', 'DevOps'],
	[r'\bdns\b', 'DNS'],
	[r'\bdocker\b', 'Docker'],
	[r'\bdom\b', 'DOM'],
	[r'\bdiscord\b', 'Discord'],
	[r'\bec2\b', 'EC2'],
	[r'\beof\b', 'EOF'],
	[r'\beol\b', 'EOL'],
	[r'\beslint(?:\.js)?\b', 'ESLint'],
	[r'\besm\b', 'ESM'],
	[r'\bfacebook\b', 'Facebook'],
	[r'\bftp\b', 'FTP'],
	[r'\bgcp\b', 'GCP'],
	[r'\bgif\b', 'GIF'],
	[r'\bgit\b', 'Git'],
	[r'\bgithub\b', 'GitHub'],
	[r'\bgpu\b', 'GPU'],
	[r'\bgraphql\b', 'GraphQL'],
	[r'\bgrunt(?:\.js)?\b', 'Grunt'],
	[r'\bgulp(?:\.js)?\b', 'Gulp'],
	[r'\bhtml\b', 'HTML'],
	[r'\bhttps\b', 'HTTPS'],
	[r'\bhttp\b', 'HTTP'],
	[r'\bide\b', 'IDE'],
	[r'\biife\b', 'IIFE'],
	[r'\bios\b', 'iOS'],
	[r'\bjavascript\b', 'JavaScript'],
	[r'\bjpeg\b', 'JPEG'],
	[r'\bjpg\b', 'JPG'],
	[r'\bjson\b', 'JSON'],
	[r'\bjsx\b', 'JSX'],
	[r'\bjquery\b', 'jQuery'],
	[r'\bjwt\b', 'JWT'],
	[r'\bk8s\b', 'K8s'],
	[r'\bkubernetes\b', 'Kubernetes'],
	[r'\blinux\b', 'Linux'],
	[r'\blsp\b', 'LSP'],
	[r'\bltr\b', 'LTR'],
	[r'\bmdn\b', 'MDN'],
	[r'\bmime\b', 'MIME'],
	[r'\bmongodb\b', 'MongoDB'],
	[r'\bmysql\b', 'MySQL'],
	[r'\bnfc\b', 'NFC'],
	[r'\bnfd\b', 'NFD'],
	[r'\bnginx\b', 'NGINX'],
	[r'\bnode\.?js\b', 'Node.js'],
	[r'\bnpm\b', 'npm'],
	[r'\boauth\b', 'OAuth'],
	[r'\bpdf\b', 'PDF'],
	[r'\bpng\b', 'PNG'],
	[r'\bposix\b', 'POSIX'],
	[r'\bpostgresql\b', 'PostgreSQL'],
	[r'\bram\b', 'RAM'],
	[r'\breact\.?js\b', 'React'],
	[r'\breddit\b', 'Reddit'],
	[r'\bredis\b', 'Redis'],
	[r'\brtl\b', 'RTL'],
	[r'\bs3\b', 'S3'],
	[r'\bsdk\b', 'SDK'],
	[r'\bsftp\b', 'SFTP'],
	[r'\bsql\b', 'SQL'],
	[r'\bsqlite\b', 'SQLite'],
	[r'\bssh\b', 'SSH'],
	[r'\bssl\b', 'SSL'],
	[r'\bstack\s?overflow\b', 'Stack Overflow'],
	[r'\bstderr\b', 'stderr'],
	[r'\bstdin\b', 'stdin'],
	[r'\bstdout\b', 'stdout'],
	[r'\bsvelte\b', 'Svelte'],
	[r'\bsvg\b', 'SVG'],
	[r'\btcp\b', 'TCP'],
	[r'\btls\b', 'TLS'],
	[r'\btsv\b', 'TSV'],
	[r'\btwitch(?:tv)?\b', 'Twitch'],
	[r'\btypescript\b', 'TypeScript'],
	[r'\bui\b', 'UI'],
	[r'\budp\b', 'UDP'],
	[r'\bumd\b', 'UMD'],
	[r'\bunicode\b', 'Unicode'],
	[r'\bunix\b', 'Unix'],
	[r'\burl\b', 'URL'],
	[r'\buri\b', 'URI'],
	[r'\butf-?8\b', 'UTF-8'],
	[r'\bux\b', 'UX'],
	[r'\buuid\b', 'UUID'],
	[r'\bvite\b', 'Vite'],
	[r'\bvue(?:\.?js)?\b', 'Vue.js'],
	[r'\bvs\s?code\b', 'VS Code'],
	[r'\b(?:webassembly|wasm)\b', 'WebAssembly'],
	[r'\bwebgl\b', 'WebGL'],
	[r'\bwebp\b', 'WebP'],
	[r'\bwebrtc\b', 'WebRTC'],
	[r'\bwebsocket\b', 'WebSocket'],
	[r'\bxml\b', 'XML'],
	[r'\bxss\b', 'XSS'],
	[r'\byaml\b', 'YAML'],
	[r'\byou\s?tube\b', 'YouTube'],
	[r'\b(?:mac\s?os(?!\s?x)|(mac\s?)?os\s?x)\b', 'macOS'],
]

const uncoco_case_sensitive_defaults = [r'\bapplication\b(?!/)', r'\bapplications\b']

// The words (in lower case) that start a match of the defaults with a `|`.
const uncoco_alternation_needles = {
	r'\b(?:webassembly|wasm)\b':                 ['webassembly', 'wasm']
	r'\b(?:mac\s?os(?!\s?x)|(mac\s?)?os\s?x)\b': ['mac', 'os']
}

const uncoco_boundary_start = r'(?<![\p{Letter}\p{Mark}\p{Number}_])'
const uncoco_boundary_end = r'(?![\p{Letter}\p{Mark}\p{Number}_])'

const uncoco_url_pattern = r'\b(?:[a-z][\d+\-.a-z]{0,31}:\/\/|www\.)\S+'
const uncoco_mime_type_pattern = r'\b(?:application|audio|font|image|message|model|multipart|text|video)\/[\da-z][\d+\-.a-z]*\b'

const uncoco_code_like_line_starts = ['import', 'export', 'const', 'let', 'var', 'type', 'interface',
	'class', 'function', 'return', 'await', 'throw']
const uncoco_control_flow_line_starts = ['if', 'for', 'while', 'switch', 'catch', 'else', 'try',
	'do', 'finally', 'case', 'default']
const uncoco_control_flow_like_line_start = r'^(?:(?:if|for|while|switch|catch)\s*\(|else(?:\s+if\s*\(|\s*(?:\{|$))|(?:try|do|finally)\s*(?:\{|$)|(?:case' +
	uncoco_boundary_end + r'[^:]+|default\s*):)'

const uncoco_identifier = r'[\w$]+'
const uncoco_code_identifier = r'[$A-Z_a-z][\w$]*'
const uncoco_list_marker = r'(?:[*+\-]|\d+\.)'
const uncoco_optional_list_marker = uncoco_list_marker + r'?\s*'
const uncoco_optional_label = '(?:' + uncoco_identifier + r':\s*)?'
const uncoco_bracket_property = r'\[[^\]]+\]'
const uncoco_member_call_property = r'(?:(?:\?\.|\.)\s*' + uncoco_identifier + r'|\??\.\s*' +
	uncoco_bracket_property + ')'
const uncoco_member_assignment_target = uncoco_identifier + r'(?:\s*' + uncoco_member_call_property +
	r'|\s*' + uncoco_bracket_property + ')+'
const uncoco_optional_assignment = '(?:(?:' + uncoco_identifier + r':|(?:(?:const|let|var)\s+)?(?:' +
	uncoco_identifier + '|' + uncoco_member_assignment_target + r')\s*=)\s*)?'
const uncoco_call_arguments = r'\((?!\s*(?:[A-Za-z][\d+\-.A-Za-z]*:\/\/|www\.|[\u{2D}0-9A-Za-z]+\.|[\w\-.]+\/|\/|#))[^\)]*\)'

const uncoco_bracket_member_access_line = '^' + uncoco_optional_label + uncoco_identifier +
	r'(?:(?:\??\.\s*)?' + uncoco_bracket_property + r'(?:\s*\.[\w$]|\s*$)|\s+' +
	uncoco_bracket_property + r'\s*\.[\w$])'
const uncoco_chained_bracket_member_access_line = '^' + uncoco_optional_label +
	uncoco_code_identifier + r'\s*(?:\??\.\s*)?' + uncoco_bracket_property + r'\s*' +
	uncoco_bracket_property + r'\s*$'
const uncoco_spaced_bracket_call_line = '^' + uncoco_optional_list_marker + r'(?:\(\s*)?' +
	uncoco_optional_assignment + uncoco_code_identifier + r'\s+' + uncoco_bracket_property + r'\s*' +
	uncoco_call_arguments + r'\s*\)?\s*;?$'
const uncoco_member_call_line = '^' + uncoco_optional_list_marker + r'(?:\(\s*)?' +
	uncoco_optional_assignment + uncoco_identifier + r'(?:\s*' + uncoco_member_call_property +
	r'\s*(?:\?\.\s*)?\(|' + uncoco_bracket_property + r'\()'
const uncoco_bare_call_line = '^' + uncoco_optional_list_marker + r'(?:\(\s*)?' +
	uncoco_optional_assignment + r'(?:new\s+)?' + uncoco_code_identifier + r'(?:\(|\s+\(\s*$)'
const uncoco_shell_prompt_line = '^' + uncoco_optional_list_marker + r'\$\s+\S+'
const uncoco_secondary_shell_prompt_line = '^' + uncoco_optional_list_marker +
	r'>\s*(?:bun|curl|deno|docker|git|node(?:js)?|npm|npx|pnpm|yarn)' + uncoco_boundary_end

const uncoco_link_label = r'\[[^\n\]]{1,200}\]'
const uncoco_link_destination = r'[^\s\)\[]+'
const uncoco_link_title = r'(?:"[^\n"]*"|' + "'[^\\n']*'" + r'|\([^\n\)]+\))'
const uncoco_link_start = r'(?:^|[\s\(])' + uncoco_link_label
const uncoco_link_inline = r'\(' + uncoco_link_destination + r'(?:[^\S\n]+' + uncoco_link_title +
	r')?\)'
const uncoco_inline_link_pattern = uncoco_link_start + uncoco_link_inline
const uncoco_link_pattern = uncoco_link_start + r'(?::[^\S\n]*' + uncoco_link_destination +
	r'(?:[^\S\n]+' + uncoco_link_title + ')?|(?:' + uncoco_link_label + ')+|' + uncoco_link_inline +
	')'

const uncoco_dot_member_access_after = r'^(?:\?\.|\.|\s+\.)\s*[\w$]+(?:\s*(?:\[|\.[\w$]|\()|\s*$)'
const uncoco_bracket_member_access_after = r'^(?:\?\.\s*)?\[[^\]]+\](?:\s*(?:\[|\.[\w$]|\()|\s*$)'
const uncoco_spaced_bracket_member_access_after = r'^\s+\[[^\]]+\]\s*(?:\[|\.[\w$])'

const uncoco_quotes = [`"`, `'`, `\``]
const uncoco_path_terminators = [`"`, `'`, `\``, `<`, `>`]
const uncoco_package_specifier_terminators = [`"`, `'`, `\``, `(`, `)`, `[`, `]`, `{`, `}`, `<`,
	`>`, `,`]
const uncoco_domain_leading_punctuation = [`(`, `[`, `{`, `<`]
const uncoco_domain_trailing_punctuation = [`.`, `,`, `;`, `:`, `!`, `?`, `)`, `]`, `}`, `>`]

// The tags of utils/jsdoc.js, by what follows them.
const uncoco_jsdoc_type_and_name_tags = ['param', 'arg', 'argument', 'property', 'prop', 'typedef',
	'callback', 'member', 'var', 'const', 'constant', 'class', 'constructor', 'module', 'namespace']
const uncoco_jsdoc_structured_type_tags = ['type', 'this', 'extends', 'augments', 'implements',
	'satisfies', 'import', 'package', 'enum']
const uncoco_jsdoc_type_tags = ['returns', 'return', 'throws', 'exception', 'yields', 'yield',
	'private', 'protected', 'public']
const uncoco_jsdoc_name_tags = ['access', 'alias', 'constructs', 'function', 'method', 'event',
	'emits', 'external', 'exports', 'fires', 'func', 'global', 'host', 'inner', 'instance', 'interface',
	'kind', 'lends', 'listens', 'memberof', 'mixes', 'mixin', 'name', 'requires', 'see', 'template',
	'tutorial', 'variation']
const uncoco_jsdoc_metadata_tags = ['author', 'borrows', 'copyright', 'license', 'version', 'since',
	'date', 'created', 'modified', 'default', 'defaultvalue']
const uncoco_jsdoc_inline_tags = ['link', 'linkcode', 'linkplain', 'tutorial', 'inheritdoc']

fn uncoco_options(options []json2.Any) !OptionObject {
	return option_object(unicorn_comment_content, options, ['checkUniformCase',
		'extendDefaultReplacements', 'replacements', 'ignore'])!
}

// uncoco_is_not_false reads an option that is true by default.
fn uncoco_is_not_false(values map[string]json2.Any, key string) bool {
	value := values[key] or { return true }
	if value is bool {
		return value
	}
	return true
}

// UncocoReplacement is an entry of prepareReplacements.
struct UncocoReplacement {
	pattern        string
	replacement    string
	case_sensitive bool
	is_default     bool
	needles        []string // one of them starts every match, in lower case; empty: not known
}

// source is the pattern of the regular expression: a default has Unicode word boundaries around it.
fn (r &UncocoReplacement) source() string {
	return if r.is_default {
		uncoco_boundary_start + r.pattern + uncoco_boundary_end
	} else {
		r.pattern
	}
}

// uncoco_needles ports getRequiredText: the word a pattern such as `\bword…` starts with.
fn uncoco_needles(pattern string) []string {
	if needles := uncoco_alternation_needles[pattern] {
		return needles
	}
	if pattern.contains('|') || !pattern.starts_with(r'\b') {
		return []string{}
	}
	mut end := 2
	for end < pattern.len && (pattern[end].is_letter() || pattern[end].is_digit()) {
		end++
	}
	if end < pattern.len && pattern[end] in [`*`, `?`, `{`] {
		// The quantifier makes the last character optional.
		end--
	}
	return if end > 2 { [pattern[2..end].to_lower_ascii()] } else { []string{} }
}

// uncoco_replacements ports prepareReplacements: the replacements in the order of the object's keys.
fn uncoco_replacements(o OptionObject) ![]UncocoReplacement {
	mut custom := map[string]json2.Any{}
	if value := o.values['replacements'] {
		custom = value.as_map()
	}
	mut out := []UncocoReplacement{}
	extend := uncoco_is_not_false(o.values, 'extendDefaultReplacements')
	mut keys := []string{}
	if extend {
		keys = uncoco_defaults.map(it[0])
		for key, _ in custom {
			if !uncoco_defaults.any(it[0] == key) {
				keys << key
			}
		}
	} else {
		keys = custom.keys()
	}
	// The keys that are array indexes come first.
	mut indexes := keys.filter(stv_canonical_index(it) >= 0)
	if indexes.len > 0 {
		indexes.sort_with_compare(fn (a &string, b &string) int {
			return stv_canonical_index(*a) - stv_canonical_index(*b)
		})
		indexes << keys.filter(stv_canonical_index(it) < 0)
		keys = indexes.clone()
	}
	mut defaults := map[string]string{}
	if extend {
		for entry in uncoco_defaults {
			defaults[entry[0]] = entry[1]
		}
	}
	for key in keys {
		value := custom[key] or {
			out << UncocoReplacement{
				pattern:        key
				replacement:    defaults[key]
				case_sensitive: key in uncoco_case_sensitive_defaults
				is_default:     true
				needles:        uncoco_needles(key)
			}
			continue
		}
		if value is bool {
			continue
		}
		mut replacement := ''
		mut case_sensitive := true
		if value is string {
			replacement = value
		} else {
			entry := value.as_map()
			replacement = (entry['replacement'] or { json2.Any('') }).str()
			case_sensitive = uncoco_is_not_false(entry, 'caseSensitive')
		}
		out << UncocoReplacement{
			pattern:        key
			replacement:    replacement
			case_sensitive: case_sensitive
			needles:        uncoco_needles(key)
		}
	}
	return out
}

// UncocoNeedle is a word that starts the matches of a replacement (its index).
struct UncocoNeedle {
	text        string
	replacement int
}

// UncocoRule is the rule with its options.
struct UncocoRule {
	replacements       []UncocoReplacement
	needles            [][]UncocoNeedle // by their first character
	always             []int            // the replacements without needles
	ignore             []UncRegexp
	check_uniform_case bool
}

fn (mut c Checker) uncoco_rule(o OptionObject) !UncocoRule {
	replacements := uncoco_replacements(o)!
	mut needles := [][]UncocoNeedle{len: 128}
	mut always := []int{}
	for i, replacement in replacements {
		if replacement.needles.len == 0 {
			always << i
		}
		for needle in replacement.needles {
			needles[needle[0]] << UncocoNeedle{needle, i}
		}
	}
	mut ignore := []UncRegexp{}
	if value := o.values['ignore'] {
		for item in value.as_array() {
			ignore << if item is string {
				c.unc_regexp(item, 'gv')!
			} else {
				if !unc_is_pattern(item) {
					return error(unc_pattern_error('ignore'))
				}
				c.unc_option_regexp(item)!
			}
		}
	}
	return UncocoRule{
		replacements:       replacements
		needles:            needles
		always:             always
		ignore:             ignore
		check_uniform_case: uncoco_is_not_false(o.values, 'checkUniformCase')
	}
}

// candidates are the replacements that may match a comment, in order. A match starts where a word
// starts, and where a masked part ends one does too, but after the parts of the `ignore` option.
fn (rule &UncocoRule) candidates(value string) []int {
	if uncomments_has_odd_case(value) {
		return []int{len: rule.replacements.len, init: index}
	}
	mut found := rule.always.clone()
	lower := value.to_lower_ascii()
	mut in_word := false
	for i in 0 .. lower.len {
		b := lower[i]
		if !uncomments_is_word(b) {
			in_word = false
			continue
		}
		if !in_word || rule.ignore.len > 0 {
			for needle in rule.needles[b] {
				if needle.replacement !in found && uncoco_has_at(lower, i, needle.text) {
					found << needle.replacement
				}
			}
		}
		in_word = true
	}
	found.sort()
	return found
}

// uncoco_has_at: the text has a word at a byte offset.
fn uncoco_has_at(text string, at int, word string) bool {
	if at + word.len > text.len {
		return false
	}
	for i in 0 .. word.len {
		if text[at + i] != word[i] {
			return false
		}
	}
	return true
}

// ---- characters

// uncoco_units is a text as its UTF-16 units.
fn uncoco_units(text string) []rune {
	return utf16_units(text).map(rune(it))
}

// uncoco_string is the text of some units.
fn uncoco_string(units []rune) string {
	return utf16_to_string(units.map(u16(it)))
}

// uncoco_unit is the unit at an index, 0 outside of the text.
fn uncoco_unit(text []rune, index int) rune {
	return if index >= 0 && index < text.len { text[index] } else { rune(0) }
}

// uncoco_point is the code point at an index, 0 outside of the text.
fn uncoco_point(text []rune, index int) rune {
	unit := uncoco_unit(text, index)
	next := uncoco_unit(text, index + 1)
	if unit >= 0xd800 && unit < 0xdc00 && next >= 0xdc00 && next < 0xe000 {
		return rune(0x10000 + ((int(unit) - 0xd800) << 10) + (int(next) - 0xdc00))
	}
	return unit
}

// uncoco_lower is a character in lower case, for the comparisons with ASCII words.
fn uncoco_lower(r rune) rune {
	return match true {
		r >= `A` && r <= `Z` { rune(int(r) + 32) }
		r == 0x212a { `k` }
		r == 0x017f { `s` }
		else { r }
	}
}

// uncoco_is_ascii_word is `[\w]` of a regular expression without the `i` flag.
fn uncoco_is_ascii_word(r rune) bool {
	return r < 0x80 && uncomments_is_word(u8(r))
}

// uncoco_is_identifier_part is `[\w$]`.
fn uncoco_is_identifier_part(r rune) bool {
	return r == `$` || uncoco_is_ascii_word(r)
}

// uncoco_is_word is [\p{Letter}\p{Mark}\p{Number}_] (isIdentifierLikeCharacter).
fn (mut c Checker) uncoco_is_word(r rune) !bool {
	if r < 0x80 {
		return uncomments_is_word(u8(r))
	}
	if r >= 0xd800 && r < 0xe000 {
		return false
	}
	return c.uncomments_test(r'^[\p{Letter}\p{Mark}\p{Number}_]', 'v', r.str())!
}

// uncoco_starts_with_word: the text starts with one of the words and no word character follows it.
fn (mut c Checker) uncoco_starts_with_word(text string, words []string) !bool {
	for word in words {
		if text.starts_with(word) {
			next, len := uncomments_char_at(text, word.len)
			if len == 0 || !c.uncoco_is_word(next)! {
				return true
			}
		}
	}
	return false
}

// ---- masks

// uncoco_line_end ports getLineEndIndex.
fn uncoco_line_end(text []rune, index int) int {
	mut end := index
	for end < text.len && text[end] != `\n` {
		end++
	}
	return if end > text.len { text.len } else { end }
}

// uncoco_mask_range ports maskRange.
fn uncoco_mask_range(mut characters []rune, start int, end int) {
	for index in start .. end {
		if index < characters.len && characters[index] != `\n` {
			characters[index] = uncoco_mask
		}
	}
}

// uncoco_mask_matches ports maskPattern.
fn uncoco_mask_matches(mut characters []rune, input &UncommentsInput, pattern UncRegexp) ! {
	mut at := 0
	for at <= input.units.len {
		found, start, end := input.exec(&pattern.regex, at)!
		if !found || (pattern.sticky && start != at) {
			break
		}
		uncoco_mask_range(mut characters, start, end)
		at = if end > start { end } else { end + 1 }
	}
}

// uncoco_fence is the run of three or more backticks or tildes at an index: its size, else 0.
fn uncoco_fence(text []rune, at int) int {
	fence := uncoco_unit(text, at)
	if fence !in [`\``, `~`] {
		return 0
	}
	mut size := 0
	for uncoco_unit(text, at + size) == fence {
		size++
	}
	return if size >= 3 { size } else { 0 }
}

// uncoco_mask_fenced_code_blocks ports maskFencedCodeBlocks: the fences are the matches of
// /^[\t ]*(?:\*\s?)?(?<fence>`{3,}|~{3,})/gmv.
fn uncoco_mask_fenced_code_blocks(mut characters []rune, text []rune) {
	mut active_start := -1
	mut active_character := rune(0)
	mut active_size := 0
	mut index := 0
	for index < text.len {
		start := index
		index++
		if start > 0 && !uncomments_is_line_ending(text[start - 1]) {
			continue
		}
		mut at := start
		for uncoco_unit(text, at) in [`\t`, ` `] {
			at++
		}
		if uncoco_unit(text, at) == `*` {
			at++
			if is_js_space(uncoco_unit(text, at)) {
				at++
			}
		}
		size := uncoco_fence(text, at)
		if size == 0 {
			continue
		}
		index = at + size
		if active_start < 0 {
			active_start = start
			active_character = text[at]
			active_size = size
		} else if text[at] == active_character && size >= active_size {
			uncoco_mask_range(mut characters, active_start, uncoco_line_end(text, start))
			active_start = -1
		}
	}
	if active_start >= 0 {
		uncoco_mask_range(mut characters, active_start, text.len)
	}
}

// uncoco_clean_line ports cleanCommentLine.
fn uncoco_clean_line(line string) string {
	start := uncomments_skip_space(line, 0)
	if start < line.len && line[start] == `*` {
		_, len := uncomments_char_at(line, start + 1)
		after := uncomments_skip_space(line, start + 1)
		return uncomments_trim(line[if after > start + 1 { start + 1 + len } else { start + 1 }..])
	}
	return uncomments_trim(line)
}

// uncoco_mask_jsdoc_examples ports maskJsdocExamples.
fn (mut c Checker) uncoco_mask_jsdoc_examples(mut characters []rune, text []rune, lines []string) ! {
	mut example_start := -1
	mut line_start := 0
	for line in lines {
		trimmed := uncoco_clean_line(line)
		if example_start >= 0 && trimmed.len > 1 && trimmed[0] == `@`
			&& uncomments_is_word(trimmed[1]) {
			uncoco_mask_range(mut characters, example_start, line_start)
			example_start = -1
		}
		if example_start < 0 && c.uncoco_starts_with_word(trimmed, ['@example'])! {
			example_start = line_start
		}
		line_start = uncoco_line_end(text, line_start) + 1
	}
	if example_start >= 0 {
		uncoco_mask_range(mut characters, example_start, text.len)
	}
}

// uncoco_remove_inline_links ports removeMarkdownInlineLinks.
fn (mut c Checker) uncoco_remove_inline_links(line string) !string {
	if !line.contains('](') {
		return line
	}
	regex := c.cached_js_regex(uncoco_inline_link_pattern, 'v')!
	runes := line.runes()
	points := runes.map(u32(it))
	mut out := []rune{cap: runes.len}
	mut at := 0
	for {
		found, start, end := regex.exec_points(points, at)!
		if !found {
			break
		}
		out << runes[at..start]
		at = end
	}
	out << runes[at..]
	return out.string()
}

// uncoco_bracket_depth_delta ports getBracketDepthDelta.
fn uncoco_bracket_depth_delta(text string) int {
	mut delta := 0
	mut quote := u8(0)
	mut index := 0
	for index < text.len {
		character := text[index]
		index++
		if quote != 0 {
			if character == `\\` {
				index++
			} else if character == quote {
				quote = 0
			}
			continue
		}
		if character == `/` && index < text.len && text[index] == `/` {
			break
		}
		if character == `/` && index < text.len && text[index] == `*` {
			end := text.index_after('*/', index + 1) or { break }
			index = end + 2
			continue
		}
		match character {
			`"`, `'`, `\`` { quote = character }
			`(`, `[`, `{` { delta++ }
			`)`, `]`, `}` { delta-- }
			else {}
		}
	}
	return delta
}

// uncoco_opening_depth ports getBracketContinuationOpeningDepth.
fn (mut c Checker) uncoco_opening_depth(line string) !int {
	if !line.contains('(') {
		return 0
	}
	cleaned := c.uncoco_remove_inline_links(uncoco_clean_line(line))!
	delta := uncoco_bracket_depth_delta(cleaned)
	if delta <= 0 {
		return 0
	}
	is_call := c.uncomments_test(uncoco_bare_call_line, 'v', cleaned)!
		|| c.uncomments_test(uncoco_member_call_line, 'v', cleaned)!
	return if is_call { delta } else { 0 }
}

// uncoco_next_depth ports getNextBracketDepth.
fn (mut c Checker) uncoco_next_depth(depth int, line string) !int {
	if depth > 0 {
		next := depth + uncoco_bracket_depth_delta(line)
		return if next > 0 { next } else { 0 }
	}
	return c.uncoco_opening_depth(line)!
}

// uncoco_is_quoted_text ports isQuotedText.
fn uncoco_is_quoted_text(text string) bool {
	return text.len >= 2 && text[0] in [`"`, `'`] && text[text.len - 1] == text[0]
		&& !text[1..text.len - 1].contains(text[..1])
}

// uncoco_strip_list_marker is `line.replace(listMarkerPattern, '')`: /^(?:[*+\-]|\d+\.)\s*/v.
fn uncoco_strip_list_marker(line string) string {
	if line == '' {
		return line
	}
	if line[0] in [`*`, `+`, `-`] {
		return uncomments_trim_start(line[1..])
	}
	mut digits := 0
	for digits < line.len && line[digits].is_digit() {
		digits++
	}
	if digits > 0 && digits < line.len && line[digits] == `.` {
		return uncomments_trim_start(line[digits + 1..])
	}
	return line
}

// uncoco_is_simple_structured_value ports isSimpleStructuredValue.
fn (mut c Checker) uncoco_is_simple_structured_value(given string) !bool {
	mut text := given
	if text.ends_with(',') {
		text = uncomments_trim_end(text[..text.len - 1])
	}
	// /\s+#/v
	mut from := 0
	for {
		hash := text.index_after('#', from) or { break }
		start := uncomments_skip_space_back(text, hash)
		if start < hash {
			text = text[..start]
			break
		}
		from = hash + 1
	}
	return uncoco_is_quoted_text(text)
		|| (text != '' && text.bytes().all(uncomments_is_word(it) || it in [`$`, `-`, `.`, `/`]))
		|| (text.len >= 2 && ((text[0] == `{` && text[text.len - 1] == `}`)
			|| (text[0] == `[` && text[text.len - 1] == `]`)))
		|| (text.starts_with('http') && c.uncomments_test(r'^https?:\/\/\S+$', 'v', text)!)
}

// uncoco_is_structured_key_value_line ports isStructuredKeyValueLine.
fn (mut c Checker) uncoco_is_structured_key_value_line(given string) !bool {
	line := uncoco_strip_list_marker(given)
	colon := line.index(':') or { return false }
	key := uncomments_trim(line[..colon])
	return (uncoco_is_quoted_text(key)
		|| (key != '' && key.bytes().all(uncomments_is_word(it) || it in [`$`, `-`])))
		&& c.uncoco_is_simple_structured_value(uncomments_trim(line[colon + 1..]))!
}

// uncoco_is_object_literal_line ports isObjectLiteralLine.
fn uncoco_is_object_literal_line(given string) bool {
	mut line := uncoco_strip_list_marker(given)
	if line.ends_with(',') {
		line = uncomments_trim_end(line[..line.len - 1])
	}
	return line.starts_with('{') && line.ends_with('}') && line.contains(':')
}

// uncoco_is_ignored_line ports isIgnoredCommentLine. A regular expression that needs a character the
// line does not have is not run.
fn (mut c Checker) uncoco_is_ignored_line(given string) !bool {
	line := uncoco_clean_line(given)
	if c.uncoco_starts_with_word(line, uncoco_code_like_line_starts)! || line.ends_with(';')
		|| line.contains('=>') || uncoco_is_object_literal_line(line)
		|| c.uncoco_is_structured_key_value_line(line)! {
		return true
	}
	if uncoco_control_flow_line_starts.any(line.starts_with(it))
		&& c.uncomments_test(uncoco_control_flow_like_line_start, 'v', line)! {
		return true
	}
	if line.contains('[') && (c.uncomments_test(uncoco_bracket_member_access_line, 'v', line)!
		|| c.uncomments_test(uncoco_chained_bracket_member_access_line, 'v', line)!
		|| (line.contains('(') && c.uncomments_test(uncoco_spaced_bracket_call_line, 'v', line)!)) {
		return true
	}
	// isCommandLine
	if (line.contains(r'$') && c.uncomments_test(uncoco_shell_prompt_line, 'v', line)!)
		|| (line.contains('>') && c.uncomments_test(uncoco_secondary_shell_prompt_line, 'v', line)!) {
		return true
	}
	return line.contains('(')
		&& c.uncomments_test(uncoco_member_call_line, 'v', c.uncoco_remove_inline_links(line)!)!
}

// uncoco_mask_ignored_lines ports maskIgnoredLines.
fn (mut c Checker) uncoco_mask_ignored_lines(mut characters []rune, text []rune, lines []string) ! {
	mut start := 0
	mut depth := 0
	for line in lines {
		line_start := start
		end := uncoco_line_end(text, start)
		start = end + 1
		if line_start >= text.len {
			break
		}
		if characters[line_start..end].any(it == uncoco_mask) {
			depth = 0
			continue
		}
		// A line is masked if it looks like code on its own, or if it is a continuation line inside
		// brackets opened by an earlier code-like line.
		opening_depth := c.uncoco_opening_depth(line)!
		if depth > 0 || opening_depth > 0 || c.uncoco_is_ignored_line(line)! {
			uncoco_mask_range(mut characters, line_start, end)
			depth = if depth > 0 { c.uncoco_next_depth(depth, line)! } else { opening_depth }
		}
	}
}

// uncoco_closing_backtick ports getClosingBacktickIndex, -1 for none.
fn uncoco_closing_backtick(characters []rune, text []rune, start int, size int) int {
	mut index := start + size
	for index < text.len {
		if characters[index] == uncoco_mask || text[index] != `\`` {
			index++
			continue
		}
		mut closing := 0
		for uncoco_unit(text, index + closing) == `\`` {
			closing++
		}
		index += closing
		if closing == size {
			return index
		}
	}
	return -1
}

// uncoco_closing_quote ports getClosingQuoteIndex, -1 for none.
fn uncoco_closing_quote(characters []rune, text []rune, start int, quote rune) int {
	mut index := start
	for {
		index++
		if index >= text.len {
			break
		}
		if characters[index] == uncoco_mask {
			continue
		}
		if text[index] == `\\` {
			index++
			continue
		}
		if text[index] == quote {
			return index + 1
		}
	}
	return -1
}

// uncoco_mask_inline_code_and_quoted_strings ports maskInlineCodeAndQuotedStrings.
fn (mut c Checker) uncoco_mask_inline_code_and_quoted_strings(mut characters []rune, text []rune) ! {
	mut index := 0
	for index < text.len {
		character := text[index]
		if characters[index] == uncoco_mask || character !in uncoco_quotes {
			index++
			continue
		}
		mut end := -1
		if character == `\`` {
			mut size := 0
			for uncoco_unit(text, index + size) == `\`` {
				size++
			}
			end = uncoco_closing_backtick(characters, text, index, size)
		} else if character == `"` || !c.uncoco_is_word(uncoco_unit(text, index - 1))! {
			end = uncoco_closing_quote(characters, text, index, character)
		} else {
			index++
			continue
		}
		// A quote with no partner is a stray one: only its line is masked.
		if end < 0 {
			end = uncoco_line_end(text, index)
		}
		uncoco_mask_range(mut characters, index, end)
		index = end
	}
}

// uncoco_is_bare_domain ports isBareDomainText and isOversizedDottedToken.
fn uncoco_is_bare_domain(text []rune) bool {
	if `.` !in text {
		return false
	}
	if text.len > 253 {
		return true
	}
	mut parts := [][]rune{}
	mut part := []rune{}
	for r in text {
		if r == `.` {
			parts << part
			part = []rune{}
		} else {
			part << uncoco_lower(r)
		}
	}
	if part.len < 2 || part.len > 63 || !part.all(it >= `a` && it <= `z`) || part.string() == 'js' {
		return false
	}
	for label in parts {
		if label.len < 1 || label.len > 63 || !label.all((it >= `a` && it <= `z`)
			|| (it >= `0` && it <= `9`) || it == `-`) {
			return false
		}
	}
	return true
}

// uncoco_mask_bare_domains ports maskBareDomains.
fn uncoco_mask_bare_domains(mut characters []rune, text []rune) {
	mut at := 0
	for at < text.len {
		if is_js_space(text[at]) {
			at++
			continue
		}
		mut start := at
		for at < text.len && !is_js_space(text[at]) {
			at++
		}
		// getTrimmedDomainRange
		mut end := at
		for start < end && text[start] in uncoco_domain_leading_punctuation {
			start++
		}
		for end > start && text[end - 1] in uncoco_domain_trailing_punctuation {
			end--
		}
		if uncoco_is_bare_domain(text[start..end]) {
			uncoco_mask_range(mut characters, start, end)
		}
	}
}

// uncoco_is_acronym ports `acronymTerms.pattern.test(text)`: the text is a term that a default
// replacement writes in upper case.
fn uncoco_is_acronym(text []rune) bool {
	word := text.map(uncoco_lower(it)).string()
	if word == 'utf8' || word == 'utf-8' {
		return true
	}
	pattern := r'\b' + word + r'\b'
	return uncoco_defaults.any(it[0] == pattern && it[1] == it[1].to_upper_ascii())
}

// uncoco_is_package_specifier ports isPackageSpecifierText and isOversizedSlashToken.
fn uncoco_is_package_specifier(text []rune) bool {
	if `/` !in text {
		return false
	}
	if text.len > 253 {
		return true
	}
	// getPackageSpecifierBase
	is_scoped := text[0] == `@`
	mut base := text.len
	for i in 0 .. text.len {
		if text[i] == `:` && uncoco_unit(text, i + 1) == `/` && uncoco_unit(text, i + 2) == `/` {
			return false
		}
		if base == text.len && text[i] in [`#`, `?`, `@`] && !(is_scoped && i == 0) {
			base = i
		}
	}
	// hasPackageSpecifierShape: the parts between the slashes are not empty.
	mut parts := 1
	mut part_start := if is_scoped { 1 } else { 0 }
	for i := part_start; i <= base; i++ {
		if i == base || text[i] == `/` {
			if i == part_start {
				return false
			}
			part_start = i + 1
			if i < base {
				parts++
			}
		} else if !uncoco_is_ascii_word(text[i]) && text[i] !in [`-`, `.`] {
			return false
		}
	}
	if parts < 2 {
		return false
	}
	// isSlashPairProse
	mut end := text.len
	if text[end - 1] in [`!`, `.`, `?`] {
		end--
	}
	slash := text.index(`/`)
	return slash >= end || `/` in text[slash + 1..end] || !uncoco_is_acronym(text[..slash])
		|| !uncoco_is_acronym(text[slash + 1..end])
}

// uncoco_mask_package_specifiers ports maskPackageSpecifiers.
fn uncoco_mask_package_specifiers(mut characters []rune, text []rune) {
	is_terminator := fn (r rune) bool {
		return r in uncoco_package_specifier_terminators || is_js_space(r)
	}
	mut at := 0
	for at < text.len {
		if is_terminator(text[at]) {
			at++
			continue
		}
		start := at
		for at < text.len && !is_terminator(text[at]) {
			at++
		}
		if uncoco_is_package_specifier(text[start..at]) {
			uncoco_mask_range(mut characters, start, at)
		}
	}
}

// uncoco_mask_links ports maskMarkdownLinks.
fn (mut c Checker) uncoco_mask_links(mut characters []rune, text []rune, input &UncommentsInput) ! {
	regex := c.cached_js_regex(uncoco_link_pattern, 'v')!
	mut at := 0
	for {
		found, start, end := input.exec(&regex, at)!
		if !found {
			break
		}
		at = end
		mut bracket := start
		for text[bracket] != `[` {
			bracket++
		}
		if characters[bracket] != uncoco_mask {
			uncoco_mask_range(mut characters, start, end)
		}
	}
}

// uncoco_mask_markup_tags ports maskMarkupTags.
fn uncoco_mask_markup_tags(mut characters []rune, text []rune) {
	is_letter := fn (r rune) bool {
		return (r >= `a` && r <= `z`) || (r >= `A` && r <= `Z`)
	}
	mut start := 0
	for start < text.len {
		tag_start := start
		start++
		if text[tag_start] != `<` || characters[tag_start] == uncoco_mask {
			continue
		}
		name_start := if uncoco_unit(text, tag_start + 1) == `/` {
			tag_start + 2
		} else {
			tag_start + 1
		}
		if !is_letter(uncoco_unit(text, name_start)) {
			continue
		}
		line_end := uncoco_line_end(text, tag_start)
		mut tag_end := tag_start + 1
		for tag_end < line_end && text[tag_end] != `>` {
			tag_end++
		}
		start = tag_end + 1
		if tag_end >= line_end {
			continue
		}
		// /^<\/?[a-z][\w\-:]*(?:[^\S\n]|\/?>)/iv
		mut at := name_start + 1
		for uncoco_is_ascii_word(uncoco_lower(text[at])) || text[at] in [`-`, `:`] {
			at++
		}
		if text[at] == `>` || (text[at] == `/` && text[at + 1] == `>`) || is_js_space(text[at]) {
			uncoco_mask_range(mut characters, tag_start, tag_end + 1)
		}
	}
}

// ---- JSDoc (utils/jsdoc.js)

// uncoco_jsdoc_value_end ports getJSDocumentValueEnd, -1 for none.
fn uncoco_jsdoc_value_end(text []rune, start int, end int) int {
	opening := uncoco_unit(text, start)
	if opening in [`{`, `[`, `(`] {
		return unb_delimited_end(text, start, end, opening)
	}
	mut index := start
	if opening in uncoco_quotes {
		index++
		for index < end {
			if text[index] == `\\` {
				index += 2
				continue
			}
			if text[index] == opening {
				return index + 1
			}
			index++
		}
		return -1
	}
	for index < end && !is_js_space(text[index]) {
		index++
	}
	return index
}

// uncoco_jsdoc_inline_tag is the end of a match of /\{\s*(?<tag>@(?:link|linkcode|linkplain|tutorial|
// inheritdoc))(?=\s|\})/iv at `start`, and where its tag starts; -1 for none. With `end`, the text ends
// there.
fn uncoco_jsdoc_inline_tag(text []rune, start int, end int) (int, int) {
	if start >= end || text[start] != `{` {
		return -1, -1
	}
	mut tag := start + 1
	for tag < end && is_js_space(text[tag]) {
		tag++
	}
	if tag >= end || text[tag] != `@` {
		return -1, -1
	}
	mut at := tag + 1
	for at < end && !is_js_space(text[at]) && text[at] != `}` {
		at++
	}
	if at < end && text[tag + 1..at].map(uncoco_lower(it)).string() in uncoco_jsdoc_inline_tags {
		return at, tag
	}
	return -1, -1
}

// uncoco_mask_jsdoc_value ports maskJSDocumentValue.
fn uncoco_mask_jsdoc_value(mut characters []rune, text []rune, from int, end int) int {
	start := unb_skip_horizontal_whitespace(text, from, end)
	if start >= end || text[start] == `-` {
		return start
	}
	value_end := uncoco_jsdoc_value_end(text, start, end)
	if value_end < 0 {
		return start
	}
	uncoco_mask_range(mut characters, start, value_end)
	return value_end
}

// uncoco_mask_jsdoc_type ports maskJSDocumentType.
fn uncoco_mask_jsdoc_type(mut characters []rune, text []rune, from int, end int) int {
	start := unb_skip_horizontal_whitespace(text, from, end)
	inline_end, _ := uncoco_jsdoc_inline_tag(text, start, end)
	if uncoco_unit(text, start) != `{` || inline_end >= 0 {
		return start
	}
	type_end := unb_delimited_end(text, start, end, `{`)
	if type_end < 0 {
		return start
	}
	uncoco_mask_range(mut characters, start, type_end)
	return type_end
}

// uncoco_mask_jsdoc_type_and_name ports maskJSDocumentTypeAndName.
fn uncoco_mask_jsdoc_type_and_name(mut characters []rune, text []rune, start int, end int) {
	value_start := unb_skip_horizontal_whitespace(text, start, end)
	if uncoco_unit(text, value_start) != `{` {
		name_end := uncoco_mask_jsdoc_value(mut characters, text, value_start, end)
		uncoco_mask_jsdoc_type(mut characters, text, unb_skip_template_whitespace(text, name_end,
			end), end)
		return
	}
	type_end := uncoco_mask_jsdoc_type(mut characters, text, value_start, end)
	if type_end != value_start {
		uncoco_mask_jsdoc_value(mut characters, text, type_end, end)
	}
}

// uncoco_mask_jsdoc_template ports maskJSDocumentTemplate and maskJSDocumentNameList.
fn uncoco_mask_jsdoc_template(mut characters []rune, text []rune, start int, end int) {
	mut name_start := unb_skip_horizontal_whitespace(text, start, end)
	if uncoco_unit(text, name_start) == `{` {
		type_end := uncoco_mask_jsdoc_type(mut characters, text, name_start, end)
		if type_end == name_start {
			return
		}
		name_start = unb_skip_template_whitespace(text, type_end, end)
	}
	mut value_end := uncoco_mask_jsdoc_value(mut characters, text, name_start, end)
	if uncoco_unit(text, value_end - 1) == `,` {
		value_end--
	}
	for value_end < end {
		comma := unb_skip_template_whitespace(text, value_end, end)
		if uncoco_unit(text, comma) != `,` {
			return
		}
		next := unb_skip_template_whitespace(text, comma + 1, end)
		value_end = uncoco_mask_jsdoc_value(mut characters, text, next, end)
	}
}

// uncoco_mask_jsdoc_see_value ports maskJSDocumentSeeValue.
fn uncoco_mask_jsdoc_see_value(mut characters []rune, text []rune, start int, end int) {
	value_start := unb_skip_horizontal_whitespace(text, start, end)
	value_end := uncoco_jsdoc_value_end(text, value_start, end)
	if value_end < 0 {
		return
	}
	inline_end, _ := uncoco_jsdoc_inline_tag(text, value_start, value_end)
	if inline_end >= 0 {
		return
	}
	rest := unb_skip_horizontal_whitespace(text, value_end, end)
	if rest < end && text[rest] != `-` {
		return
	}
	uncoco_mask_range(mut characters, value_start, value_end)
}

// uncoco_mask_jsdoc_inline_tags ports maskJSDocumentInlineTagSyntax and getJSDocumentInlineTagEnd.
fn uncoco_mask_jsdoc_inline_tags(mut characters []rune, text []rune) {
	mut next := 0
	for next < text.len {
		start := next
		next++
		value_start, tag_start := uncoco_jsdoc_inline_tag(text, start, text.len)
		if value_start < 0 {
			continue
		}
		uncoco_mask_range(mut characters, tag_start, value_start)
		end := uncoco_line_end(text, start)
		mut quote := rune(0)
		mut target_end := -1
		mut has_target := false
		mut index := value_start
		for index < end {
			character := text[index]
			if character == `\\` {
				index += 2
				continue
			}
			if quote != 0 {
				if character == quote {
					quote = 0
				}
			} else if character in uncoco_quotes {
				quote = character
				has_target = true
			} else if character == `|` && target_end < 0 {
				target_end = index
			} else if is_js_space(character) {
				if has_target && target_end < 0 {
					target_end = index
				}
			} else if character == `}` {
				break
			} else {
				has_target = true
			}
			index++
		}
		tag_end := if index < end { index } else { end }
		uncoco_mask_range(mut characters, value_start, if target_end < 0 {
			tag_end
		} else {
			target_end
		})
		next = tag_end + 1
	}
}

// uncoco_mask_jsdoc_syntax ports maskJSDocumentSyntax.
fn uncoco_mask_jsdoc_syntax(mut characters []rune, text []rune) {
	tags := unb_jsdoc_tags(text)
	for i, tag in tags {
		start := tag.content_start
		line_end := uncoco_line_end(text, tag.line_start)
		end := if i + 1 < tags.len { tags[i + 1].line_start } else { text.len }
		mut tag_start := tag.line_start
		for text[tag_start] != `@` {
			tag_start++
		}
		uncoco_mask_range(mut characters, tag_start, start)
		if tag.name in uncoco_jsdoc_type_and_name_tags {
			uncoco_mask_jsdoc_type_and_name(mut characters, text, start, end)
		} else if tag.name in uncoco_jsdoc_structured_type_tags {
			// maskJSDocumentTypeOrValue
			value_start := unb_skip_horizontal_whitespace(text, start, end)
			if uncoco_mask_jsdoc_type(mut characters, text, value_start, end) == value_start {
				uncoco_mask_jsdoc_value(mut characters, text, value_start, end)
			}
		} else if tag.name in uncoco_jsdoc_type_tags {
			uncoco_mask_jsdoc_type(mut characters, text, start, end)
		} else if tag.name == 'see' {
			uncoco_mask_jsdoc_see_value(mut characters, text, start, line_end)
		} else if tag.name == 'template' {
			uncoco_mask_jsdoc_template(mut characters, text, start, end)
		} else if tag.name in uncoco_jsdoc_name_tags {
			uncoco_mask_jsdoc_value(mut characters, text, start, line_end)
		} else if tag.name in uncoco_jsdoc_metadata_tags {
			uncoco_mask_range(mut characters, start, line_end)
		}
	}
	uncoco_mask_jsdoc_inline_tags(mut characters, text)
}

// uncoco_searchable ports getSearchableCommentValue.
fn (mut c Checker) uncoco_searchable(value string, text []rune, is_jsdoc bool, ignore []UncRegexp) ![]rune {
	mut characters := text.clone()
	lower := value.to_lower_ascii()
	lines := value.split('\n')
	input := uncomments_input(text.map(u32(it)))
	if value.contains('```') || value.contains('~~~') {
		uncoco_mask_fenced_code_blocks(mut characters, text)
	}
	if value.contains('@example') {
		c.uncoco_mask_jsdoc_examples(mut characters, text, lines)!
	}
	if is_jsdoc {
		uncoco_mask_jsdoc_syntax(mut characters, text)
	}
	c.uncoco_mask_ignored_lines(mut characters, text, lines)!
	c.uncoco_mask_inline_code_and_quoted_strings(mut characters, text)!
	if value.contains('://') || lower.contains('www.') {
		uncoco_mask_matches(mut characters, &input, c.unc_regexp(uncoco_url_pattern, 'iv')!)!
	}
	uncoco_mask_bare_domains(mut characters, text)
	if value.contains('/') {
		uncoco_mask_matches(mut characters, &input, c.unc_regexp(uncoco_mime_type_pattern, 'iv')!)!
		uncoco_mask_package_specifiers(mut characters, text)
	}
	if value.contains(']') {
		c.uncoco_mask_links(mut characters, text, &input)!
	}
	if value.contains('<') {
		uncoco_mask_markup_tags(mut characters, text)
	}
	for pattern in ignore {
		uncoco_mask_matches(mut characters, &input, pattern)!
	}
	return characters
}

// ---- matches

// uncoco_is_path_like ports isPathLikeMatch for the match [start, end).
fn (mut c Checker) uncoco_is_path_like(text []rune, start int, end int) !bool {
	previous := uncoco_unit(text, start - 1)
	next := uncoco_unit(text, end)
	is_before_extension := next == `.` && c.uncoco_is_word(uncoco_unit(text, end + 1))!
	if previous in [`.`, `_`, `\\`] || next in [`_`, `\\`] || is_before_extension
		|| (previous == `/` && (next == `/` || `.` in text[start..end])) {
		return true
	}
	if next != `/` {
		return false
	}
	// /\.[\p{Letter}\p{Number}_]/v.test(getPathTextAfterIndex(…))
	mut i := end + 1
	for i < text.len && text[i] !in uncoco_path_terminators && !is_js_space(text[i]) {
		if text[i] == `.` && i + 1 < text.len
			&& c.uncomments_test(r'^[\p{Letter}\p{Number}_]', 'v', uncoco_point(text, i + 1).str())! {
			return true
		}
		i++
	}
	return false
}

// uncoco_is_property_access ports isPropertyAccessMatch for the match [start, end).
fn (mut c Checker) uncoco_is_property_access(text []rune, start int, end int) !bool {
	if uncoco_unit(text, end) == `[`
		|| (uncoco_unit(text, end) == `?` && uncoco_unit(text, end + 1) == `.`)
		|| (uncoco_unit(text, start - 1) == `.` && uncoco_unit(text, start - 2) == `?`)
		|| (uncoco_unit(text, start - 1) == `[` && (c.uncoco_is_word(uncoco_unit(text, start - 2))!
			|| (uncoco_unit(text, start - 2) == `.` && uncoco_unit(text, start - 3) == `?`))) {
		return true
	}
	if `.` in text[start..end] {
		return false
	}
	// The line of the match ends at its first line ending, which can be inside the match.
	line_end := if `\n` in text[start..end] { end } else { uncoco_line_end(text, end) }
	mut next := end
	for next < line_end && is_js_space(text[next]) {
		next++
	}
	if next == line_end || text[next] in [`(`, `.`, `[`] {
		// /(?:^|[^\w$])[\w$]+\s*(?:\?\.|\.|\s+\.)\s*$/v on the line before the match
		skip_back := fn [text] (from int) int {
			mut at := from
			for at > 0 && text[at - 1] != `\n` && is_js_space(text[at - 1]) {
				at--
			}
			return at
		}
		mut before := skip_back(start)
		if uncoco_unit(text, before - 1) == `.` {
			before--
			if uncoco_unit(text, before - 1) == `?` {
				before--
			}
			if uncoco_is_identifier_part(uncoco_unit(text, skip_back(before) - 1)) {
				return true
			}
		}
	}
	if next == line_end || text[next] !in [`.`, `?`, `[`] {
		return false
	}
	after := uncoco_string(text[end..line_end])
	return c.uncomments_test(uncoco_dot_member_access_after, 'v', after)!
		|| c.uncomments_test(uncoco_bracket_member_access_after, 'v', after)!
		|| c.uncomments_test(uncoco_spaced_bracket_member_access_after, 'v', after)!
}

// uncoco_should_skip ports shouldSkipMatch.
fn (mut c Checker) uncoco_should_skip(text []rune, start int, end int) !bool {
	return uncoco_unit(text, start - 1) == `-` || uncoco_unit(text, end) in [`-`, `(`]
		|| c.uncoco_is_path_like(text, start, end)! || c.uncoco_is_property_access(text, start, end)!
}

// uncoco_casing_key ports normalizeForCasingComparison.
fn (mut c Checker) uncoco_casing_key(text string) !string {
	mut runes := []rune{}
	for r in text.runes() {
		if r < 0x80 {
			if u8(r).is_letter() || u8(r).is_digit() {
				runes << r
			}
		} else if c.uncomments_test(r'^[\p{Letter}\p{Number}]', 'v', r.str())! {
			runes << r
		}
	}
	return uncomments_lower(runes.string())
}

// uncoco_is_uniform_casing_change: the replacement only changes the case of a match that is all in lower
// or all in upper case.
fn (mut c Checker) uncoco_is_uniform_casing_change(value string, replacement string) !bool {
	is_mixed := value != uncomments_lower(value)
		&& value != utf16_to_string(jsregexp.js_to_upper(utf16_units(value)))
	return !is_mixed && c.uncoco_casing_key(value)! == c.uncoco_casing_key(replacement)!
}

// uncoco_problem ports getReplacementProblem: at most one report.
fn (mut c Checker) uncoco_problem(rule &UncocoRule, comment SourceToken) ![]Finding {
	value := c.unb_comment_value(comment)
	candidates := rule.candidates(value)
	if candidates.len == 0 {
		return []Finding{}
	}
	source := c.src[comment.start..comment.end]
	text := uncoco_units(value)
	is_jsdoc := comment.kind == .block_comment && source.starts_with('/**')
		&& (source.len < 4 || source[3] != `*`)
	searchable := c.uncoco_searchable(value, text, is_jsdoc, rule.ignore)!
	input := uncomments_input(searchable.map(u32(it)))
	mut best_start := -1
	mut best_end := -1
	mut best_replacement := ''
	for candidate in candidates {
		replacement := rule.replacements[candidate]
		regex := c.cached_js_regex(replacement.source(), if replacement.case_sensitive {
			'u'
		} else {
			'iu'
		})!
		mut at := 0
		for at <= text.len {
			found, start, end := input.exec(&regex, at)!
			if !found {
				break
			}
			at = if end > start { end } else { end + 1 }
			if end == start || searchable[start..end].any(it == uncoco_mask) {
				continue
			}
			matched := uncoco_string(text[start..end])
			if matched == replacement.replacement || (!rule.check_uniform_case
				&& c.uncoco_is_uniform_casing_change(matched, replacement.replacement)!)
				|| c.uncoco_should_skip(text, start, end)! {
				continue
			}
			if best_start < 0 || start < best_start {
				best_start = start
				best_end = end
				best_replacement = replacement.replacement
			}
			break
		}
	}
	if best_start < 0 {
		return []Finding{}
	}
	matched := uncoco_string(text[best_start..best_end])
	start := comment.start + (source.index(value) or { 2 }) + uncoco_string(text[..best_start]).len
	end := start + matched.len
	return [
		Finding{
			stmt:       c.position_range(start, end)
			message_id: 'comment-content'
			data:       {
				'value':       matched
				'replacement': best_replacement
			}
			has_fix:    true
			fix:        fix_replace_range(start, end, best_replacement)
			text_loc:   true
		},
	]
}

// uncoco_directive_label is the label of a directive comment, '' for another comment.
fn uncoco_directive_label(value string) string {
	label, _, _ := parse_directive(value) or { return '' }
	return label
}

// uncoco_is_eslint_directive ports isEslintDirective: sourceCode.getInlineConfigNodes() (of the line
// comments, only `eslint-disable-line` and `eslint-disable-next-line`) and eslintDirectivePattern,
// /^\s*(?:eslint(?:-env)?|global|exported)(?![\p{Letter}\p{Mark}\p{Number}_])/v.
fn (mut c Checker) uncoco_is_eslint_directive(comment SourceToken) !bool {
	value := c.unb_comment_value(comment)
	label := uncoco_directive_label(value)
	if label in ['eslint-disable-line', 'eslint-disable-next-line']
		|| (label != '' && comment.kind == .block_comment) {
		return true
	}
	return comment.kind == .block_comment && c.uncss_is_configuration_comment(value)!
}

// uncss_is_configuration_comment is eslintDirectivePattern alone, which is all that tells them in a .css
// file (the rule makes a new object of each comment there, and getInlineConfigNodes() has the others).
fn (mut c Checker) uncss_is_configuration_comment(value string) !bool {
	return c.uncoco_starts_with_word(uncomments_trim_start(value), ['eslint', 'global', 'exported'])!
}

fn (mut c Checker) lint_unicorn_comment_content(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	rule := c.uncoco_rule(uncoco_options(c.rule_options(unicorn_comment_content))!)!
	if rule.replacements.len == 0 {
		return findings
	}
	// The bracket depth goes on across adjacent line comments: commented-out code that spans several of
	// them is not rewritten on its continuation lines.
	mut depth := 0
	mut previous_end := -1
	for comment in c.file_comments(root) {
		stats.checked++
		if comment.kind == .shebang_comment || c.uncoco_is_eslint_directive(comment)! {
			depth = 0
			previous_end = -1
			continue
		}
		is_line := comment.kind == .line_comment
		if !is_line || previous_end < 0 {
			depth = 0
		} else if depth > 0 {
			between := c.src[previous_end..comment.start]
			if between.count('\n') != 1 || uncomments_trim(between) != '' {
				depth = 0
			}
		}
		if depth <= 0 {
			findings << c.uncoco_problem(&rule, comment)!
		}
		if is_line {
			depth = c.uncoco_next_depth(depth, c.unb_comment_value(comment))!
			previous_end = comment.end
		} else {
			depth = 0
			previous_end = -1
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// uncss_comment_content is the rule on a .css file.
fn (mut f CssFile) uncss_comment_content() ! {
	mut c := f.checker
	rule := c.uncoco_rule(uncoco_options(f.options)!)!
	f.uncss_on_root()
	for comment in f.uncss_comments() {
		if c.uncss_is_configuration_comment(c.unb_comment_value(comment))! {
			continue
		}
		for finding in c.uncoco_problem(&rule, comment)! {
			f.uncss_add(finding)
		}
	}
}
