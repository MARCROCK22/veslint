module rules

import svelte_compiler

// Three segments in the first line, none in the second, one in the third.
fn test_source_map_positions() {
	lines := svc_decode_mappings('AAAA,IAAI,CAAC;;AAEE')
	assert lines.len == 3
	assert lines[0].map([it.column, it.source_line, it.source_column]) == [[0, 0, 0], [4, 0, 4],
		[5, 0, 5]]
	assert lines[1].len == 0
	assert lines[2].map([it.column, it.source_line, it.source_column]) == [[0, 2, 7]]
	line, column := svc_source_position(lines, 0, 2)?
	assert line == 0 && column == 2
	// After the last segment of the line, and in a line without segments: the last one before.
	last, last_column := svc_source_position(lines, 0, 9)?
	assert last == 0 && last_column == 9
	empty, empty_column := svc_source_position(lines, 1, 3)?
	assert empty == 0 && empty_column == 5
	past, past_column := svc_source_position(lines, 7, 3)?
	assert past == 2 && past_column == 7
	if _, _ := svc_source_position([][]SvcSegment{len: 2}, 1, 0) {
		assert false
	}
}

fn test_line_starts_and_columns() {
	assert svc_line_starts('a\r\nb\rc\nd') == [0, 3, 5, 7]
	// Two UTF-16 units and four bytes.
	assert svc_advance('😀ñb', 0, 2) == 4
	assert svc_advance('😀ñb', 0, 3) == 6
	assert svc_advance('😀ñb', 6, -3) == 0
	assert svc_advance('ab', 0, 9) == 2
}

// A script whose text is one line shorter once transpiled, between two parts of the file.
fn test_remap() {
	text := '<script lang="ts">\ntype A = 1;\nlet b;\n</script>\n<p>{b}</p>\n'
	mut remap := SvcRemap{
		text: text
	}
	remap.append_original(18)
	remap.append_transpiled(text.index('</script>')?, 'let b;\n', 'AAEA,IAAI,CAAC')
	remap.append_original(text.len)
	assert remap.code == '<script lang="ts">let b;\n\n</script>\n<p>{b}</p>\n'
	name := remap.code.index('b;')?
	b := remap.warning(SvcWarning{
		start: name
		end:   name + 1
	})
	assert b.start == text.index('b;')? && b.end == b.start + 1
	// In the markup, what is there moves with it.
	markup := remap.code.index('<p>')?
	w := remap.warning(SvcWarning{
		start: markup
		end:   markup + 3
	})
	assert text[w.start..w.end] == '<p>'
	// The start of the file, and the end of its first character, are no place for the plugin.
	first := remap.warning(SvcWarning{
		start: 0
		end:   1
	})
	assert first.start == svelte_compiler.no_pos && first.end == svelte_compiler.no_pos
}
