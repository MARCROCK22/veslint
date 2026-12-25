module main

// The V side of tools/syntax_fuzz.mjs: what veslint's parser gives for each text of a JSON list of
// `[text, tsx, script]`, a line each: `e<TAB>position<TAB>message` for the first error (in UTF-16
// units), `t<TAB>hash of the ESTree` without errors (the ESTree with FUZZ_TREES), `x<TAB>…` when the
// converter fails.
import crypto.sha1
import estree
import json2
import jsregexp
import os
import treesitter
import tsgo

fn main() {
	for tsx in [false, true] {
		tables := treesitter.converter_tables(tsx)
		tsgo.convert_language(tsx, tables.language, tables.symbol, tables.field)
	}
	ts_parser := treesitter.new_parser()!
	tsx_parser := treesitter.new_tsx_parser()!
	for item in json2.decode[json2.Any](os.read_file(os.args[1])!)!.as_array() {
		entry := item.as_array()
		tsx := entry[1].bool()
		println(answer(entry[0].str(), tsx, entry[2].bool(), if tsx {
			&tsx_parser
		} else {
			&ts_parser
		}))
	}
}

fn answer(code string, tsx bool, script bool, parser &treesitter.Parser) string {
	converted := tsgo.convert(code, tsx, script)
	if converted.status == .diagnostics {
		first := converted.diagnostics[0]
		return 'e\t${first.pos}\t${first.text.replace('\n', '\\n')}'
	}
	if converted.status != .rows {
		return 'x\t${converted.status}'
	}
	rows := parser.adopt_rows(converted.rows, converted.count) or { return 'x\t${err.msg()}' }
	tree := estree.convert_with(treesitter.root_node(rows), code, tsx, estree.Options{
		module:          !script
		typescript_rows: true
		regexp_valid:    fn (pattern string, flags string) bool {
			return jsregexp.regexp_new(estree.utf16_units(pattern), flags) != none
		}
	}) or {
		treesitter.rows_free(rows)
		return 'x\t${err.msg()}'
	}
	text := tree.serialize()
	treesitter.rows_free(rows)
	if os.getenv('FUZZ_TREES') != '' {
		return 't\t${text.replace('\n', '\\n')}'
	}
	return 't\t${sha1.hexhash(text)}'
}
