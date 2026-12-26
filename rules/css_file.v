module rules

import css { Kind, Node, Place }
import json2
import time
import treesitter { Ident }

// A .css file is linted as ESLint lints it with the language of @eslint/css 2.0.1 (CSSLanguage and
// CSSSourceCode): the tree is css-tree's (css/), the rules are those of the plugin and nothing is
// asked to tsgo. The rules visit the steps of the traversal; what they report comes out in the order
// ESLint's calls of their visitors give.

// css_prefix is the prefix of the ids of the rules of @eslint/css.
pub const css_prefix = 'css/'

// is_css_path: the file has the extension of the language.
pub fn is_css_path(path string) bool {
	return path.len >= 4 && path[path.len - 4] == `.` && path[path.len - 3..].to_lower() == 'css'
}

// is_css_rule: the rule is one of @eslint/css's.
pub fn is_css_rule(name string) bool {
	return name.starts_with(css_prefix)
}

// CssOptions is what the configuration of a .css file says of its language.
pub struct CssOptions {
pub:
	// plugin is the name the configuration gives the plugin; empty for a file of any other language.
	plugin   string
	tolerant bool
	// custom_syntax is the data of `customSyntax`, and syntax_key what tells it from any other.
	custom_syntax ?css.CustomSyntax
	syntax_key    string
	// The opening delimiters of `templateEngineSyntax`, which some rules of unicorn read: what each item
	// of a list says, or the keys of an object; and the keys of either of them.
	template_openers []string
	template_keys    []string
}

// rule_name is the name veslint has for a rule of the configuration: the plugin of @eslint/css may
// have another one in it.
fn (cfg &LintConfig) rule_name(id string) string {
	return css_rule_name(id, cfg.css.plugin)
}

// unsupported_language is the language of the file when the rule is not for it (its meta.languages
// has others): what ESLint says of it in a comment that turns the rule on.
fn (cfg &LintConfig) unsupported_language(name string) ?string {
	if cfg.css.plugin == '' {
		if uncss_is_only_rule(name) {
			return 'js/js'
		}
		return none
	}
	if name.starts_with('unicorn/') && name !in unicorn_css_rules {
		return cfg.css.plugin + '/css'
	}
	return none
}

// unicorn_css_rules are the rules of eslint-plugin-unicorn that are for CSS too (meta.languages).
const unicorn_css_rules = ['unicorn/comment-content', 'unicorn/consistent-compound-words',
	'unicorn/empty-brace-spaces', 'unicorn/escape-case', 'unicorn/expiring-todo-comments',
	'unicorn/filename-case', 'unicorn/id-match', 'unicorn/indent', 'unicorn/name-replacements',
	'unicorn/no-abusive-eslint-disable', 'unicorn/no-adjacent-block-comments',
	'unicorn/no-asterisk-prefix-in-documentation-comments', 'unicorn/no-conflicting-constraints',
	'unicorn/no-empty-file', 'unicorn/no-leading-empty-lines', 'unicorn/no-loss-of-precision',
	'unicorn/no-manually-wrapped-comments', 'unicorn/no-missing-local-resource',
	'unicorn/no-shorthand-property-overrides', 'unicorn/no-transition-all', 'unicorn/no-zero-fractions',
	'unicorn/number-literal-case', 'unicorn/prefer-https', 'unicorn/prefer-literal-ascii',
	'unicorn/prefer-named-character-references', 'unicorn/relative-url-style',
	'unicorn/single-line-block-comment-style', 'unicorn/string-content',
	'unicorn/text-encoding-identifier-case']

// CssLinter lints .css files, one at a time.
pub struct CssLinter {
mut:
	// The lexer of the last custom syntax: it keeps the definitions it has read.
	lexer &css.Lexer = unsafe { nil }
	key   string
	// What css/use-baseline knows, once a file needs it.
	baseline &CssBaseline = unsafe { nil }
	// What the rules that other languages have too take of the ones for TypeScript: no client and no
	// tree, only the text, the options and the regular expressions (made with the first file).
	checker &Checker = unsafe { nil }
}

// CssFile is the .css file being linted.
struct CssFile {
	src     string
	path    string // absolute
	root    &Node
	locator &css.Locator
	steps   []css.Step
	// language is what the configuration says of the language.
	language CssOptions
mut:
	comments []css.Comment
	lexer    &css.Lexer
	baseline &CssBaseline = unsafe { nil }
	checker  &Checker
	reports  []CssReport
	// What the rules of css_shared.v share: the comments as the code for TypeScript takes them, the
	// directives of sourceCode.getDisableDirectives(), and the tokens of the text once a rule needs
	// them.
	comment_tokens []SourceToken
	directives     []DirectiveComment
	tokens         []css.TextToken
	has_tokens     bool
	numbers        map[i64][]UncssNumber // of a node, by its place (uncss_numbers)
	names          []UncssName
	has_names      bool
	// What the rule that runs is, and where in the traversal: the index of the step, and the selector
	// of its visitor (at).
	rule     string
	place    int
	options  []json2.Any
	step     int
	selector string
}

// CssReport is a report with what orders it among the ones at the same line and column.
struct CssReport {
	finding  Finding
	step     int
	selector string
	place    int
}

// lint_file lints the text of a file (without its BOM); `path` is its absolute path.
pub fn (mut l CssLinter) lint_file(config LintConfig, src string, path string, mut stats Stats) !FileLint {
	sw := time.new_stopwatch()
	parsed := css.parse_tailwind_style_sheet(src, config.css.tolerant, if syntax := config.css.custom_syntax {
		syntax.tailwind
	} else {
		css.Tailwind.zero()
	})
	locator := &css.Locator{
		...css.new_locator(src)
	}
	if parsed.errors.len > 0 {
		stats.parse_ms += ms(sw.elapsed())
		stats.findings += parsed.errors.len
		return FileLint{
			findings:      parsed.errors.map(css_fatal(it, locator))
			parsing_error: true
		}
	}
	if l.lexer == unsafe { nil } || l.key != config.css.syntax_key {
		l.lexer = css.new_lexer(config.css.custom_syntax)
		l.key = config.css.syntax_key
	}
	l.lexer.set_locator(locator)
	if l.checker == unsafe { nil } {
		l.checker = &Checker{}
	}
	l.checker.src = src
	mut file := &CssFile{
		src:      src
		path:     path
		root:     parsed.root
		locator:  locator
		steps:    css.steps(parsed.root)
		comments: parsed.comments
		language: config.css
		lexer:    l.lexer
		checker:  l.checker
	}
	stats.parse_ms += ms(sw.elapsed())
	inline := file.inline_config(config)
	if thrown := loading_throw(inline.rules, config, inline.added, path) {
		return IError(thrown)
	}
	mut severities := map[string]int{}
	for setting in inline.rules {
		if !uncss_is_rule(setting.name) {
			continue
		}
		file.rule = setting.name
		file.place = rule_place(setting.name, config.places, inline.added)
		file.options = setting.options
		severities[setting.name] = setting.severity
		rule_sw := time.new_stopwatch()
		if setting.name == css_use_baseline && l.baseline == unsafe { nil } {
			l.baseline = new_css_baseline()
		}
		file.baseline = l.baseline
		file.lint_rule()!
		stats.rule_ms[setting.name] += ms(rule_sw.elapsed())
	}
	findings := apply_disable_directives(src, file.sorted_findings(severities, config.css.plugin),
		inline, config)
	stats.findings += findings.len
	return FileLint{
		findings: findings
	}
}

// css_fatal is ESLint's fatal problem for an error of css-tree's parser.
fn css_fatal(problem css.ParseError, locator &css.Locator) Finding {
	place := locator.place(problem.offset)
	return Finding{
		stmt:         Ident{
			start_byte: problem.offset
			row:        place.line - 1
		}
		rule:         problem_rule
		message_id:   'fatal'
		text:         'Parsing error: ${problem.message}'
		line_loc:     true
		fixed_line:   place.line
		fixed_column: place.column
	}
}

// inline_config reads the comments of the file, as CSSSourceCode.getInlineConfigNodes,
// applyInlineConfig and getDisableDirectives.
fn (mut f CssFile) inline_config(config LintConfig) InlineConfig {
	mut result := InlineConfig{
		rules: config.rules.clone()
	}
	for comment in f.comments {
		label, value, justification := parse_directive(comment.value) or { continue }
		if !label.starts_with('eslint') || label == 'eslint-env' {
			continue
		}
		start := f.locator.place(comment.start)
		end := f.locator.place(comment.end)
		result.comments << DirectiveComment{
			label:         label
			value:         value
			justification: justification
			start:         comment.start
			end:           comment.end
			at:            Ident{
				start_byte: comment.start
				row:        start.line - 1
				end_byte:   comment.end
			}
			line:          start.line
			column:        start.column
			end_line:      end.line
			end_column:    end.column
			placed:        true
		}
	}
	f.directives = result.comments.filter(it.label in uncss_directive_labels
		&& (it.label != 'eslint-disable-line' || it.line == it.end_line))
	apply_directive_comments(f.src, mut result, config)
	return result
}

// sorted_findings are the findings of the rules in the order ESLint reports them: the one of the
// traversal, then of the selectors of the visitors of a node, then of the rules. `plugin` is the
// name of the plugin in the configuration.
fn (f &CssFile) sorted_findings(severities map[string]int, plugin string) []Finding {
	reports := f.reports
	mut order := []int{len: reports.len, init: index}
	order.sort_with_compare(fn [reports] (a &int, b &int) int {
		ra := reports[*a]
		rb := reports[*b]
		if ra.step != rb.step {
			return ra.step - rb.step
		}
		if ra.selector != rb.selector {
			return if ra.selector < rb.selector { -1 } else { 1 }
		}
		if ra.place != rb.place {
			return ra.place - rb.place
		}
		return *a - *b
	})
	mut out := []Finding{cap: reports.len}
	for i in order {
		finding := reports[i].finding
		out << Finding{
			...finding
			severity:  severities[finding.rule]
			listed_id: if plugin == 'css' || !is_css_rule(finding.rule) {
				''
			} else {
				'${plugin}/${finding.rule[css_prefix.len..]}'
			}
		}
	}
	return out
}

// at sets where the rule is: the step of the traversal and the selector of the visitor that runs
// there, written `<its attributes><its identifiers><its text>` (one digit each), which is how
// ESLint's ESQueryParsedSelector.compare orders the selectors of a node.
@[inline]
fn (mut f CssFile) at(step int, selector string) {
	f.step = step
	f.selector = selector
}

// report adds a problem of the rule that runs, from a place of the file to another; `offset` is the
// byte where it starts.
fn (mut f CssFile) report(finding Finding, offset int, start Place, end Place) {
	f.reports << CssReport{
		finding:  Finding{
			...finding
			rule:             f.rule
			stmt:             Ident{
				start_byte: offset
				row:        start.line - 1
				end_byte:   offset
			}
			line_loc:         true
			fixed_line:       start.line
			fixed_column:     start.column
			fixed_end_line:   end.line
			fixed_end_column: end.column
		}
		step:     f.step
		selector: f.selector
		place:    f.place
	}
}

// report_node reports a node.
fn (mut f CssFile) report_node(node &Node, finding Finding) {
	f.report_range(node.start, node.end, finding)
}

// report_name reports the start of a node, `length` UTF-16 units long.
fn (mut f CssFile) report_name(node &Node, length int, finding Finding) {
	start := f.locator.place(node.start)
	f.report(finding, node.start, start, Place{start.line, start.column + length})
}

// report_range reports a part of the text.
fn (mut f CssFile) report_range(from int, to int, finding Finding) {
	f.report(finding, from, f.locator.place(from), f.locator.place(to))
}

// text is the text of a node.
@[inline]
fn (f &CssFile) text(node &Node) string {
	return node.text(f.src)
}

// lint_rule runs the rule.
fn (mut f CssFile) lint_rule() ! {
	match f.rule {
		css_font_family_fallbacks { f.font_family_fallbacks() }
		css_no_duplicate_imports { f.no_duplicate_imports() }
		css_no_duplicate_keyframe_selectors { f.no_duplicate_keyframe_selectors() }
		css_no_empty_blocks { f.no_empty_blocks() }
		css_no_important { f.no_important() }
		css_no_invalid_at_rule_placement { f.no_invalid_at_rule_placement() }
		css_no_invalid_at_rules { f.no_invalid_at_rules()! }
		css_no_invalid_named_grid_areas { f.no_invalid_named_grid_areas() }
		css_no_invalid_properties { f.no_invalid_properties()! }
		css_no_unmatchable_selectors { f.no_unmatchable_selectors() }
		css_prefer_logical_properties { f.prefer_logical_properties() }
		css_relative_font_units { f.relative_font_units()! }
		css_selector_complexity { f.selector_complexity() }
		css_use_baseline { f.use_baseline() }
		css_use_layers { f.use_layers()! }
		else { f.uncss_lint_rule()! }
	}
}

// css_is: the node is there and is of the kind.
@[inline]
fn css_is(node &Node, kind Kind) bool {
	return node != unsafe { nil } && node.kind == kind
}

// css_in: the node is a child of a block of a node of the kind (`Rule > Block > …`).
@[inline]
fn css_in(node &Node, owner Kind) bool {
	return css_is(node.parent, .block) && css_is(node.parent.parent, owner)
}

// css_units is the length of a text in UTF-16 units.
fn css_units(text string) int {
	return css.utf16_length(text, 0, text.len)
}

// css_option is the value of an option of a rule, which its schema has checked.
fn css_option(options []json2.Any, key string) ?json2.Any {
	if options.len == 0 {
		return none
	}
	return options[0].as_map()[key] or { return none }
}

fn css_bool_option(options []json2.Any, key string) bool {
	value := css_option(options, key) or { return false }
	return value.bool()
}

// css_list_option are the texts of a list.
fn css_list_option(options []json2.Any, key string) []string {
	value := css_option(options, key) or { return []string{} }
	return value.as_array().map(it.str())
}
