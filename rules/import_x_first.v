module rules

import estree
import json2
import time
import treesitter { node_start }

// Port of the `import-x/first` rule of eslint-plugin-import-x 4.20.4, with its option, and of
// `import-x/imports-first`, its name of before.

const ix_first_messages = {
	'absolute': 'Absolute imports should come before relative imports.'
	'order':    'Import in body of module; reorder to top.'
}

fn ix_first_options(options []json2.Any) !bool {
	if options.len == 0 {
		return false
	}
	option := options[0]
	if option is string && option in ['absolute-first', 'disable-absolute-first'] {
		return option == 'absolute-first'
	}
	return error('the option of `${import_x_first}` must be "absolute-first" or "disable-absolute-first"')
}

// IxMisplaced is an import after another statement, and the text that moves: from the end of the
// statement before it.
struct IxMisplaced {
	node  int
	start int
	end   int
}

// ix_first_start ports getStartWithDecorators: `@dec() export class A {}` starts at its decorators.
fn ix_first_start(t &estree.EsTree, node int) int {
	start := t.nodes[node].start
	if t.typ(node) in [.export_named_declaration, .export_default_declaration] {
		decorators := t.list(prm_child(t, node, .declaration), .decorators) or { return start }
		if decorators.len > 0 && t.nodes[decorators[0]].start < start {
			return t.nodes[decorators[0]].start
		}
	}
	return start
}

// ix_starts_with_break is `/^\s*\n/.test(text)`, which is also `/^[^\S\n]*\n/`.
fn ix_starts_with_break(text string) bool {
	for r in text.runes() {
		if r == `\n` {
			return true
		}
		if !is_js_space(r) {
			return false
		}
	}
	return false
}

// ix_first_moved is the text of the fix of the last import that moves: the file up to its end, with
// the imports after `after` (the last import in its place, or else the last directive).
fn (c &Checker) ix_first_moved(t &estree.EsTree, moved []IxMisplaced, after int, after_directive bool) string {
	src := c.src
	// Without a semicolon only a line break ends an import: one that shared the line of another
	// statement starts a line unless the code before it ends with `;`.
	mut inserted := ''
	for m in moved {
		text := src[m.start..m.end]
		previous := if inserted != '' {
			inserted
		} else if after >= 0 {
			src[t.nodes[after].start..t.nodes[after].end]
		} else {
			';'
		}
		trimmed := sfcs_trim_start(text)
		inserted += if ix_starts_with_break(text)
			|| (trimmed.len < text.len && previous.ends_with(';')) {
			text
		} else {
			'\n' + trimmed
		}
	}
	mut at := 0
	if after < 0 {
		separator := inserted[..inserted.len - sfcs_trim_start(inserted).len]
		inserted = js_trim(inserted)
		inserted += if separator.contains('\n') || inserted.ends_with(';') {
			separator
		} else {
			'\n'
		}
		at = ix_first_start(t, ix_body(t, t.root)[0])
	} else {
		if after_directive {
			inserted = '\n' + sfcs_trim_start(inserted)
		}
		at = t.nodes[after].end
		if (after_directive || !inserted.ends_with(';')) && !ix_starts_with_break(src[at..]) {
			inserted += '\n'
		}
	}
	mut out := src[..at] + inserted
	mut last := at
	for m in moved {
		if m.start > last {
			out += src[last..m.start]
		}
		last = m.end
	}
	return out
}

fn (mut c Checker) lint_import_x_first(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	return c.ix_lint_first(root, abs_path, import_x_first, mut stats)!
}

fn (mut c Checker) lint_import_x_imports_first(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	return c.ix_lint_first(root, abs_path, import_x_imports_first, mut stats)!
}

fn (mut c Checker) ix_lint_first(root C.vt_node, abs_path string, rule string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	absolute_first := ix_first_options(c.rule_options(rule))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	body := c.ix_program_body(t)
	mut others := 0
	mut any_expressions := false
	mut any_relative := false
	mut last_import := -1
	mut last_directive := -1
	mut misplaced := []IxMisplaced{}
	mut sorts := true
	mut last_sorted := 0
	for i, node in body {
		typ := t.typ(node)
		if !any_expressions && typ == .expression_statement {
			if _ := ix_string(t, prm_child(t, node, .expression)) {
				last_directive = node
				continue
			}
		}
		any_expressions = true
		if typ !in [.import_declaration, .ts_import_equals_declaration] {
			others++
			continue
		}
		stats.checked++
		if absolute_first {
			named := if typ == .import_declaration {
				prm_child(t, node, .source)
			} else {
				prm_child(t, node, .module_reference)
			}
			value := if typ == .import_declaration {
				ix_string(t, named) or { '' }
			} else {
				ix_string(t, prm_child(t, named, .expression)) or { '' }
			}
			if value.starts_with('.') {
				any_relative = true
			} else if any_relative {
				findings << Finding{
					stmt:       c.es_tree_position(t, named)
					message_id: 'absolute'
				}
			}
		}
		if others == 0 {
			last_import = node
			continue
		}
		// An import whose names are used before it stays, and so do the ones after it.
		if sorts {
			if ts_node := t.ts_node(node) {
				tree := c.scope_tree(root)
				for variable in c.es_declared_variables(root, ts_node) {
					for reference in tree.variables[variable].references {
						if node_start(tree.references[reference].identifier) < t.nodes[node].end {
							sorts = false
							break
						}
					}
					if !sorts {
						break
					}
				}
			}
		}
		if sorts {
			last_sorted = misplaced.len
		}
		misplaced << IxMisplaced{
			node:  node
			start: t.nodes[body[i - 1]].end
			end:   t.nodes[node].end
		}
	}
	if misplaced.len == 0 {
		stats.eval_ms += ms(sw.elapsed())
		return findings
	}
	tokens := c.un_tokens(t)
	moved := misplaced[..last_sorted + 1].clone()
	after := if last_import >= 0 { last_import } else { last_directive }
	// A comment on an import that moves would stay behind.
	can_fix := (after < 0 || ix_trailing_comments(t, tokens, t.nodes[after].end).len == 0)
		&& moved.all(tokens.comments_before(t.nodes[it.node].start).len == 0
			&& ix_trailing_comments(t, tokens, it.end).len == 0)
	for i, m in misplaced {
		mut fixes := []Fix{}
		if can_fix && i < last_sorted {
			// ESLint's own: a fix that changes nothing.
			fixes << fix_insert_at(m.end, '')
		} else if can_fix && i == last_sorted {
			fixes << fix_replace_range(0, m.end, c.ix_first_moved(t, moved, after, last_import < 0
				&& last_directive >= 0))
		}
		findings << c.with_fixes(Finding{
			stmt:       c.es_tree_position(t, m.node)
			message_id: 'order'
		}, fixes)!
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
