module rules

import json2
import scslre
import time

// Port of the `regexp/no-super-linear-backtracking` rule of eslint-plugin-regexp 3.3.3 with its option
// (`report`: "certain" or "potential") and its fix: the quantifiers that cause polynomial or
// exponential backtracking, found by scslre (scslre/).

const regexp_no_super_linear_backtracking_messages = {
	'self':  'This quantifier can reach itself via the loop {{parent}}. Using any string accepted by {{attack}}, this can be exploited to cause at least polynomial backtracking.{{exp}}'
	'trade': 'The quantifier {{start}} can exchange characters with {{end}}. Using any string accepted by {{attack}}, this can be exploited to cause at least polynomial backtracking.{{exp}}'
}

// rxslb_options tells whether the option `report` is "potential".
fn rxslb_options(options []json2.Any) !bool {
	o := option_object(regexp_no_super_linear_backtracking, options, ['report'])!
	return o.string_value('report', ['certain', 'potential'])! == 'potential'
}

fn (mut c Checker) lint_regexp_no_super_linear_backtracking(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	uncertain := rxslb_options(c.rule_options(regexp_no_super_linear_backtracking))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for re in c.rx_parsed_regexps(root, abs_path) {
		stats.checked++
		ast := &re.ast
		a := c.rx_analysis(&re)
		reports := scslre.analyse(a,
			no_move:                 true
			assume_rejecting_suffix: uncertain
				&& c.rx_usage_of_pattern(root, t, re.regexp_node) != .whole
		)
		for report in reports {
			exp := if report.exponential {
				' This is going to cause exponential backtracking resulting in exponential worst-case runtime behavior.'
			} else if c.rx_usage_of_pattern(root, t, re.regexp_node) != .whole {
				' This might cause exponential backtracking.'
			} else {
				''
			}
			attack := c.rx_attack(report.characters, re.flags)
			start_range := rx_node_range(ast, report.start)
			mut finding := if report.kind == .self {
				c.rx_report(t, &re, start_range, 'self', {
					'exp':    exp
					'attack': attack
					'parent': rx_mention_node(ast, report.end)
				})
			} else {
				start, end := c.rx_ast_range(t, &re.source, start_range)
				other_start, other_end := c.rx_ast_range(t, &re.source, rx_node_range(ast, report.end))
				Finding{
					stmt:       c.position_range(if other_start < start {
						other_start
					} else {
						start
					}, if other_end > end {
						other_end
					} else {
						end
					})
					message_id: 'trade'
					data:       {
						'exp':    exp
						'attack': attack
						'start':  rx_mention_node(ast, report.start)
						'end':    rx_mention_node(ast, report.end)
					}
					text_loc:   true
				}
			}
			mut tables := c.rx_tables()
			if source := scslre.fix(a, report, mut tables) {
				finding = rx_with_fix(finding, c.rx_fix_replace_node(t, &re, rx_node_range(ast, ast.root),
					source))
			}
			findings << finding
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
