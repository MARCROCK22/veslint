module importx

import json2
import os

// The tags of block comments: tests/doc_comment_cases.json has the ones eslint-plugin-import-x reads
// (tools/gen_doc_comment_cases.mjs). DOC_COMMENT_CASES=FILE checks other cases.
fn test_doc_tags() {
	file := os.getenv_opt('DOC_COMMENT_CASES') or {
		os.join_path(os.dir(os.dir(@FILE)), 'tests', 'doc_comment_cases.json')
	}
	cases := json2.decode[json2.Any](os.read_file(file)!)!.as_array()
	mut problems := 0
	for item in cases {
		pair := item.as_array()
		got := json2.encode(doc_tags(pair[0].str()).map([it.tag, it.description]))
		expected := json2.encode(pair[1])
		if got != expected {
			problems++
			if problems < 30 {
				println('${json2.encode(pair[0])}:\n  ${got}\n  expected\n  ${expected}')
			}
		}
	}
	println('${cases.len} cases, ${problems} problems')
	assert problems == 0
	assert cases.len > 0
}

fn test_styles() ? {
	comments := [
		DocComment{
			text: ' Deprecated: please use'
		},
		DocComment{
			text: ' something else.'
		},
		DocComment{},
		DocComment{
			block: true
			text:  '* @deprecated no'
		},
	]
	assert doc_of(comments, ['jsdoc'])? == [DocTag{'deprecated', 'no', 'no '}]
	assert doc_of(comments, ['tomdoc', 'jsdoc'])? == [
		DocTag{'deprecated', '', 'please use something else.'},
	]
	assert doc_of(comments[2..3], ['tomdoc', 'jsdoc']) == none
}
