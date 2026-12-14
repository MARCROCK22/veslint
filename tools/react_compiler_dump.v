module main

// The V side of tests/react-compiler/compare.mjs: runs react_compiler/ over files and prints what
// tests/react-compiler/oracle.mjs prints for them.
//
//   react_compiler_dump dump <mode> <list> [<options>]
//                                              mode: all or infer (see oracle_lib.mjs). The options are
//                                              the JSON of the ones of the rules. The list has a
//                                              `<path>\t<name ESLint gives the file>` per line. Prints
//                                              `@@file <name>` and the dump of each
//   react_compiler_dump babel <list>           the tree and the scopes, for babel_diff.mjs
//   react_compiler_dump time <list> [<runs> [all]]   the time of every file (ms) and its events; all: in mode all
import json2
import os
import time
import offsets
import treesitter
import estree
import tsgo
import jsregexp
import react_compiler

fn read_source(path string) string {
	raw := os.read_file(path) or { return '' }
	text, _ := offsets.decode_utf8(raw)
	src, _ := offsets.strip_bom(text)
	return src
}

struct Parsers {
	ts  treesitter.Parser
	tsx treesitter.Parser
}

fn new_parsers() Parsers {
	for tsx in [false, true] {
		tables := treesitter.converter_tables(tsx)
		tsgo.convert_language(tsx, tables.language, tables.symbol, tables.field)
	}
	return Parsers{
		ts:  treesitter.new_parser() or { panic(err) }
		tsx: treesitter.new_tsx_parser() or { panic(err) }
	}
}

fn (p &Parsers) estree(src string, name string) !(estree.EsTree, []react_compiler.Comment) {
	parser := if name.ends_with('x') { &p.tsx } else { &p.ts }
	converted := tsgo.convert(src, parser.is_tsx(), false)
	if converted.status != .rows {
		return error('not TypeScript: ${converted.status}')
	}
	tree := parser.adopt_rows(converted.rows, converted.count)!
	defer {
		treesitter.rows_free(tree)
	}
	root := treesitter.root_node(tree)
	t := estree.convert_with(root, src, name.ends_with('x'), estree.Options{
		module:       true
		regexp_valid: fn (pattern string, flags string) bool {
			return jsregexp.regexp_new(estree.utf16_units(pattern), flags) != none
		}
	})!
	return t, comments_of(root, &t, src)
}

// comments_of are the comments of the file, as the rules give them (rules/react_compiler_rules.v).
fn comments_of(root C.vt_node, t &estree.EsTree, src string) []react_compiler.Comment {
	mut comments := []react_compiler.Comment{}
	first, last := treesitter.flat_range(root)
	for i in first .. last + 1 {
		node := treesitter.flat_node(root, i)
		if treesitter.node_kind(node) != 'comment' {
			continue
		}
		start, end := treesitter.node_start(node), treesitter.node_end(node)
		line, column := t.line_column(start)
		end_line, end_column := t.line_column(end)
		comments << react_compiler.Comment{
			text: src[start + 2..end].trim_string_right('*/')
			loc:  react_compiler.SourceLocation{
				start_line:   line
				start_column: column
				end_line:     end_line
				end_column:   end_column
				start:        start
				end:          end
			}
		}
	}
	return comments
}

fn run(p &Parsers, path string, name string, options react_compiler.Options) !react_compiler.Result {
	src := read_source(path)
	t, comments := p.estree(src, name)!
	result := react_compiler.lint(&t, src, name, options, comments)
	if result.skipped != '' {
		return error(result.skipped)
	}
	return result
}

fn main() {
	if os.args.len < 3 {
		eprintln('usage: react_compiler_dump dump|babel|time …')
		exit(2)
	}
	parsers := new_parsers()
	mut options := react_compiler.Options{
		trace: os.args[1] == 'dump'
	}
	if os.args[1] == 'dump' && os.args.len > 4 {
		options = react_compiler.parse_options([json2.decode[json2.Any](os.args[4]) or { panic(err) }])
		options.trace = true
	}
	list := if os.args[1] == 'dump' { os.args[3] } else { os.args[2] }
	if (os.args[1] == 'dump' && os.args[2] == 'all') || (os.args[1] == 'time' && os.args.len > 4) {
		options.compilation_mode = .all
		options.assume_react_code = true
	}
	for line in os.read_lines(list) or { panic(err) } {
		path, name := line.split_once('\t') or { continue }
		match os.args[1] {
			'dump' {
				println('@@file ${name}')
				flush_stdout()
				result := run(&parsers, path, name, options) or {
					println('@@skipped ${err}')
					continue
				}
				println(result.dump)
			}
			'babel' {
				println('@@file ${name}')
				flush_stdout()
				src := read_source(path)
				t, _ := parsers.estree(src, name) or {
					println('@@skipped ${err}')
					continue
				}
				println(react_compiler.dump_babel(&t) or {
					println('@@skipped ${err}')
					continue
				})
			}
			else {
				runs := if os.args.len > 3 { os.args[3].int() } else { 1 }
				start := time.now()
				mut note := ''
				for _ in 0 .. runs {
					result := run(&parsers, path, name, options) or {
						note = '${err}'
						break
					}
					note = '${result.events.len} events'
				}
				println('${f64(time.since(start).microseconds()) / 1000 / runs:.2f}\t${name}\t${note}')
			}
		}
	}
}
