module rules

import estree
import offsets
import treesitter { named_children, node_end, node_kind, node_start }

// A rule of ESLint may throw: with options that its schema takes and it cannot use, as a pattern that is
// no regular expression. ESLint stops the whole run at the first one and gives nothing of any file, and so
// does veslint, with its words.

// LintThrow is the error of a lint ESLint stops the run at. Its text is ESLint's, without the trace.
pub struct LintThrow {
	Error
pub:
	text string
}

// msg is what ESLint prints of it.
pub fn (e LintThrow) msg() string {
	return e.text
}

// selector_error starts the error of a selector, of esquery, and empty_selector is the one of a selector
// with nothing in it.
const selector_error = 'Syntax error in selector '
const empty_selector = "Cannot read properties of undefined (reading 'type')"

// selector_rules are the rules with a selector in their options, a listener of the rule: ESLint parses
// them once it has created every rule, and nothing else throws in what those rules read of them.
const selector_rules = [no_restricted_syntax, stylistic_indent, stylistic_no_extra_parens,
	stylistic_padding_line_between_statements, svelte_indent, unicorn_isolated_functions,
	unicorn_template_indent, vue_script_indent]

// document_selector_rules are the ones of eslint-plugin-vue that go through the document of a .vue file:
// vue-eslint-parser parses their selectors, at the end of the Program.
const document_selector_rules = [vue_no_restricted_syntax, vue_no_extra_parens]

// option_throw is what a rule throws for what veslint finds reading its options (the error of
// effective_options), or '' when ESLint does not throw it.
pub fn option_throw(rule string, problem string) string {
	message := problem.replace_once('`${rule}`: ', '')
	if rule in document_selector_rules && message.starts_with(selector_error) {
		return message.all_after_last('" at position ').all_after_first(': ')
	}
	if message.starts_with('Invalid regular expression: /')
		|| message.starts_with('Invalid flags supplied to RegExp constructor')
		|| message.starts_with(selector_error) || message == unph_scheme_error
		|| message == unph_text_error || message == unc_pattern_error('ignore')
		|| message == unc_pattern_error('directoryRoots')
		|| (message == empty_selector && (rule in selector_rules || rule in document_selector_rules)) {
		return message
	}
	return ''
}

// loading_throw is the error of the first rule on in a file that throws when ESLint creates it, in the
// order ESLint does, or else when it parses their selectors; none when they all start.
fn loading_throw(settings []RuleSetting, config LintConfig, added []string, path string) ?LintThrow {
	mut first := -1
	for i, setting in settings {
		if setting.throws == '' || setting.name in document_selector_rules {
			continue
		}
		if first >= 0 {
			parses := setting.name in selector_rules
			if parses != (settings[first].name in selector_rules) {
				if !parses {
					first = i
				}
				continue
			}
			if rule_place(setting.name, config.places, added) > rule_place(settings[first].name, config.places, added) {
				continue
			}
		}
		first = i
	}
	if first < 0 {
		return none
	}
	if settings[first].name in selector_rules {
		return selector_throw(settings[first].throws, path)
	}
	id := config.rule_id(settings[first].name)
	return LintThrow{
		text: "Error while loading rule '${id}': ${settings[first].throws}\nOccurred while linting ${path}"
	}
}

fn selector_throw(message string, path string) LintThrow {
	return LintThrow{
		text: '${message}\nOccurred while linting ${path}'
	}
}

// rule_id is the name the configuration gives a rule (rule_name is the other way round).
fn (cfg &LintConfig) rule_id(name string) string {
	return if cfg.css.plugin != '' && is_css_rule(name) {
		cfg.css.plugin + '/' + name[css_prefix.len..]
	} else {
		name
	}
}

// Visit is a moment of the traversal: ESLint gets to a node, or leaves it.
struct Visit {
	start int // the bytes of the node
	end   int
	exit  bool
}

// is_before tells whether ESLint gets to the moment before another one.
fn (v Visit) is_before(other Visit) bool {
	at := if v.exit { v.end } else { v.start }
	other_at := if other.exit { other.end } else { other.start }
	if at != other_at {
		return at < other_at
	}
	if v.exit != other.exit {
		return v.exit
	}
	return if v.exit { v.start > other.start } else { v.end > other.end }
}

// NodeThrow is what a rule throws at a node of the traversal: the error of its lint.
struct NodeThrow {
	Error
	message string
	rule    string
	place   int // of the rule in the order ESLint runs them
	visit   Visit
}

fn (e NodeThrow) msg() string {
	return e.message
}

// visiting tells which node a rule that may throw is at.
fn (mut c Checker) visiting(node C.vt_node) {
	c.visited = Visit{
		start: node_start(node)
		end:   node_end(node)
	}
}

// leaving tells which node a rule that may throw is at, when ESLint leaves it.
fn (mut c Checker) leaving(t &estree.EsTree, node int) {
	c.visited = Visit{
		start: t.nodes[node].start
		end:   t.nodes[node].end
		exit:  true
	}
}

// leaving_program: the rule is at the end of the Program.
fn (mut c Checker) leaving_program(root C.vt_node) {
	c.visiting_program(root)
	c.visited = Visit{
		...c.visited
		exit: true
	}
}

// visiting_program: the rule is at the Program, which starts at its first token (in a .vue file, where
// vue-eslint-parser says).
fn (mut c Checker) visiting_program(root C.vt_node) {
	mut start := 0
	if c.is_vue() {
		start = int_max(c.vue.doc.script.program_start, 0)
	} else {
		for child in named_children(root) {
			if node_kind(child) !in ['comment', 'hash_bang_line'] {
				start = node_start(child)
				break
			}
		}
	}
	c.visited = Visit{
		start: start
		end:   max_int // every node is in it
	}
}

// throw_first keeps what a rule threw at the node it was visiting, unless another one threw before it
// in the file: ESLint stops at the first one. `place` is that of the rule (rule_place).
fn (mut c Checker) throw_first(rule string, place int, message string) {
	if first := c.thrown {
		if first.visit.is_before(c.visited) || (first.visit == c.visited && first.place <= place) {
			return
		}
	}
	c.thrown = NodeThrow{
		message: message
		rule:    rule
		place:   place
		visit:   c.visited
	}
}

// node_throw is the error of what the rules of a file threw at its nodes.
fn (c &Checker) node_throw(config LintConfig, lines offsets.LineStarts, path string) ?LintThrow {
	thrown := c.thrown or { return none }
	line, _ := c.line_column(lines, thrown.visit.start)
	return LintThrow{
		text: '${thrown.message}\nOccurred while linting ${path}:${line}\nRule: "${config.rule_id(thrown.rule)}"'
	}
}
