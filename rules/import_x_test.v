module rules

import os

// The categories of node-exports-info 1.6.2 for the Node.js versions of a package's `engines.node`,
// as `resolve` chooses one (generated with node: getCategoriesForRange and selectMostRestrictive; `!`
// when the range throws). $CATEGORY_CASES names a file with more of them, as `range<TAB>category`.
fn test_exports_category() {
	mut cases := {
		'>= 18':                 'pattern-trailers-no-dir-slash+json-imports'
		'>=10':                  'pre-exports'
		'^12.20.0 || >=14.13':   'patterns'
		'*':                     'pre-exports'
		'':                      'pre-exports'
		'14':                    'broken-dir-slash-conditions'
		'~16.14':                'pattern-trailers+json-imports'
		'16.9':                  ''
		'16.9.x':                ''
		'>=16.0.0 <16.9.0':      'patterns'
		'13.1.2':                'broken'
		'13.5':                  'experimental'
		'13.7.0 - 13.9':         'conditions'
		'12.18.1':               'broken-dir-slash-conditions'
		'^17':                   'pattern-trailers-no-dir-slash'
		'17.0.1':                'pattern-trailers-no-dir-slash'
		'>17.0':                 'pattern-trailers-no-dir-slash+json-imports'
		'^20.19':                'require-esm'
		'20.18 || 22.12':        'pattern-trailers-no-dir-slash+json-imports'
		'24':                    'strips-types'
		'^24.14':                'subpath-imports-slash'
		'>=24.14':               'strips-types'
		'24.13.0':               'strips-types'
		'>=25.4':                'subpath-imports-slash'
		'26.x':                  'subpath-imports-slash'
		'<12':                   'pre-exports'
		'0.10 || 0.12':          'pre-exports'
		'not a range':           '!'
		'>=16.10 <17 || ^18.12': 'pattern-trailers'
		'<10 >20':               ''
		'^22.18':                'strips-types'
		'22.17.1':               'require-esm'
		'>=12.17.0-rc.1':        'pre-exports'
		'16.14.0-beta':          ''
		'25.3.9':                'strips-types'
		'=19.0.0':               'pattern-trailers-no-dir-slash+json-imports'
		'<=14.18':               'pre-exports'
		'~14.19.1':              'pattern-trailers'
	}
	for line in os.read_lines(os.getenv('CATEGORY_CASES')) or { []string{} } {
		cases[line.all_before('\t')] = line.all_after('\t')
	}
	mut wrong := []string{}
	for range, expected in cases {
		category := ix_exports_category(range) or { '!' }
		if category != expected {
			wrong << '${range}: ${category}, not ${expected}'
		}
	}
	assert wrong == []
}
