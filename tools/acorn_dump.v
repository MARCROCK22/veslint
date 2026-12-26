module main

// The V side of tools/acorn_diff.mjs: acorn.describe of each text of a file, one line each. The file has,
// for each text, `<function of parse_at.v> <ts or js> <bytes>\n<text>\n`.
//
//	acorn_dump <file> [first text] [how many]
import acorn
import os

fn main() {
	data := os.read_file(os.args[1]) or { panic(err) }
	first := if os.args.len > 2 { os.args[2].int() } else { 0 }
	last := first + if os.args.len > 3 { os.args[3].int() } else { data.len }
	mut at := 0
	mut index := 0
	for at < data.len && index < last {
		line_end := data.index_after('\n', at) or { break }
		head := data[at..line_end].split(' ')
		text := data[line_end + 1..line_end + 1 + head[2].int()]
		at = line_end + 1 + text.len + 1
		index++
		if index > first {
			println(acorn.describe(head[0], text, head[1] == 'ts'))
		}
	}
}
