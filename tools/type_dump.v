module main

// The V side of tools/type_diff.mjs: the type veslint's TypeScript gives each identifier of the files of
// a JSON list of `[tsconfig, file…]`, a line each: `file<TAB>start<TAB>end<TAB>type`, in bytes.
import json2
import os
import time
import tsgo

fn main() {
	for item in json2.decode[json2.Any](os.read_file(os.args[1])!)!.as_array() {
		names := item.as_array().map(it.str())
		print_types(names[0], names[1..]) or { println('${names[0]}\t0\t0\terror: ${err}') }
	}
}

fn print_types(tsconfig string, files []string) ! {
	mut client := tsgo.start(tsgo.binary_path(), os.dir(tsconfig), 60 * time.second)!
	defer {
		client.shutdown()
	}
	client.initialize()!
	snap := client.create_snapshot([tsconfig])!
	project := snap.projects[0].handle
	for file in files {
		tree := client.source_file_ast_tree(snap.snapshot, project, file)!
		mut index := 1
		for tree.node_end_byte(index) >= 0 || tree.node_kind(index) != 0 {
			node := index
			index++
			if tree.node_kind(node) != identifier {
				continue
			}
			typ := client.types_at_locations(snap.snapshot, project, [tree.node_handle(node)])![0]
			text := if typ.is_null() {
				'(none)'
			} else {
				client.type_to_string(snap.snapshot, project, typ.id)!
			}
			println('${file}\t${tree.node_token_start(node)}\t${tree.node_end_byte(node)}\t${text.replace('\n', '\\n')}')
		}
	}
}

// identifier is SyntaxKind.Identifier of TypeScript 7.1.2.
const identifier = u32(79)
