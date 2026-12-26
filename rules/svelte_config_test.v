module rules

import json2
import svelte

// The static reading of svelte.config.js (svelte_config.v): the cases of svelte-eslint-parser's
// tests/src/svelte-config/parser.ts, and more whose results its parseConfig 1.13.0 gives.

struct SvcfgCase {
	code   string
	runes  int = -1
	routes string
	async  bool
}

const svcfg_cases = [
	SvcfgCase{
		code:   "export default {kit:{files:{__proto__:{routes:'p'}}}}"
		routes: 'p'
	},
	SvcfgCase{
		code: "const {a, ...files} = {a: 1, __proto__:{routes:'p'}}; export default {kit:{files}}"
	},
	SvcfgCase{
		code: "export default {kit:{files:{[{__proto__: null}]: 1, routes: 'r'}}}"
	},
	SvcfgCase{
		code:  'export default {compilerOptions: {runes: true}, [{__proto__: null}]: 1}'
		runes: 1
	},
	SvcfgCase{
		code: "export default {kit:{files:{[{toString: 1}]: 1, routes: 'r'}}}"
	},
	SvcfgCase{
		code:   "export default {kit:{files:{[/a/ig]: 1, '/a/gi': 2, ...'ab', routes: 'r'}}}"
		routes: 'r'
	},
	SvcfgCase{
		code:  'export default {compilerOptions:{runes:true}}'
		runes: 1
	},
	SvcfgCase{
		code:  'const opt = {compilerOptions:{runes:true}}\nexport default opt'
		runes: 1
	},
	SvcfgCase{
		code:  'const compilerOptions = {runes:true}\nexport default {compilerOptions}'
		runes: 1
	},
	SvcfgCase{
		code:   'const kit = {files:{routes:"src/custom"}}\nconst compilerOptions = {runes:false}\nexport default {compilerOptions,kit}'
		runes:  0
		routes: 'src/custom'
	},
	SvcfgCase{
		code:  'const opt = {compilerOptions:{runes:true}}\nexport default {...opt}'
		runes: 1
	},
	SvcfgCase{
		code:  'const key = "compilerOptions"\nexport default {[key]:{runes:false}}'
		runes: 0
	},
	SvcfgCase{
		code:  'const {compilerOptions} = {compilerOptions:{runes:true}}\nexport default {compilerOptions}'
		runes: 1
	},
	SvcfgCase{
		code:  'const {compilerOptions = {runes:true}} = {}\nexport default {compilerOptions}'
		runes: 1
	},
	SvcfgCase{
		code: 'export default {compilerOptions:{}}'
	},
	SvcfgCase{
		code:   "export default {kit:{files:{routes:'a', routes:'b'}}}"
		routes: 'b'
	},
	SvcfgCase{
		code: "export default {kit:{files:{routes:'a', hooks: () => 1}}}"
	},
	SvcfgCase{
		code: 'export default {compilerOptions:{runes: undefined}}'
	},
	SvcfgCase{
		code: 'export default {compilerOptions:{runes: missing}}'
	},
	SvcfgCase{
		code: 'var a = {runes:true}; var a = {runes:false}; export default {compilerOptions: a}'
	},
	SvcfgCase{
		code:  "export default {compilerOptions:{runes: 'yes'}, kit: {files: {routes: 1}}}"
		runes: 1
	},
	SvcfgCase{
		code:  'export default {...{compilerOptions:{runes:true}}, compilerOptions: {runes: false}}'
		runes: 0
	},
	SvcfgCase{
		code:  'export default {compilerOptions: {runes: true}, ...unknownThing}'
		runes: 1
	},
	SvcfgCase{
		code: 'const [a, {b = {runes: true}}] = [1, {}]; export default {compilerOptions: b}'
	},
	SvcfgCase{
		code: 'export default defineConfig({compilerOptions:{runes:true}})'
	},
	SvcfgCase{
		code: "const x = {files: {routes: 'r'}}; export default {kit: {...x, files: {...x.files}}}"
	},
	SvcfgCase{
		code:   "const x = {files: {routes: 'r'}}; export default {kit: {...x}}"
		routes: 'r'
	},
	SvcfgCase{
		code:  'export default {compilerOptions: {runes: {}}}'
		runes: 1
	},
	SvcfgCase{
		code:  'export default {compilerOptions: {runes: 0n}}'
		runes: 0
	},
	SvcfgCase{
		code: 'export default {compilerOptions: {runes: null}}'
	},
	SvcfgCase{
		code:  'export default {compilerOptions: {experimental: {async: true}}}'
		async: true
	},
	SvcfgCase{
		code: 'export default {compilerOptions: {experimental: {async: 1, customRenderer: true}}}'
	},
	SvcfgCase{
		code:  'const experimental = {async: true}; export default {compilerOptions: {runes: true, experimental}}'
		runes: 1
		async: true
	},
	// Spreads: what they surely do not have, `null` and `undefined`.
	SvcfgCase{
		code:  'const a = {}; export default {compilerOptions: {runes: true, ...a, ...null, ...undefined}}'
		runes: 1
	},
	SvcfgCase{
		code: 'export default {compilerOptions: {runes: true, ...{runes: unknownThing}}}'
	},
	SvcfgCase{
		code:  'export default {compilerOptions: {runes: true, ...unknownThing}}'
		runes: 1
	},
	SvcfgCase{
		code: 'export default {compilerOptions: {...unknownThing}}'
	},
	// The rest of a pattern, computed keys, array patterns.
	SvcfgCase{
		code:   "const {compilerOptions, ...rest} = {compilerOptions: {runes: true}, kit: {files: {routes: 'r'}}}; export default rest"
		routes: 'r'
	},
	SvcfgCase{
		code:  "const {'kit': kit, a: {b, ...rest}} = {a: {b: 1, runes: false}, kit: 1}; export default {compilerOptions: rest}"
		runes: 0
	},
	SvcfgCase{
		code:   "const {[key]: a, ...rest} = {kit: {files: {routes: 'r'}}}; export default rest"
		routes: ''
	},
	SvcfgCase{
		code:   "const key = 'k'; const {[key]: kit} = {k: {files: {routes: 'r'}}}; export default {kit}"
		routes: 'r'
	},
	SvcfgCase{
		code:   "const {a, b: {c}, files} = {files: {routes: 'r'}, b: {}}; export default {kit: {files}}"
		routes: 'r'
	},
	SvcfgCase{
		code:   "const {hooks, ...files} = {routes: 'r', hooks: 1}; export default {kit: {files}}"
		routes: 'r'
	},
	SvcfgCase{
		code: 'const [...rest] = [{runes: true}]; export default {compilerOptions: rest}'
	},
	// Cycles.
	SvcfgCase{
		code: 'const a = {...a, runes: b}, b = a; export default {compilerOptions: a}'
	},
	SvcfgCase{
		code: 'const files = {routes: files}; export default {kit: {files}}'
	},
]

fn test_svelte_config_static_reading() {
	for case in svcfg_cases {
		got := svcfg_parse(case.code)
		assert got.runes == case.runes, case.code
		assert got.routes == case.routes, case.code
		assert got.async == case.async, case.code
	}
}

// svelte_parse_options: svelteFeatures.runes (even neither true nor false) wins; a given
// svelteConfig replaces svelte.config.js (whose path is looked for from the file: there is none
// above this directory's files).
fn test_svelte_parse_options() {
	path := @FILE
	for text, want in {
		'{}':                                                                                                            svelte.ParseOptions{}
		'{"parserOptions": {"svelteFeatures": {"runes": false}}}':                                                       svelte.ParseOptions{
			features_set: true
			features:     .off
		}
		'{"parserOptions": {"svelteFeatures": {"runes": true}, "svelteConfig": {"compilerOptions": {"runes": false}}}}': svelte.ParseOptions{
			features_set: true
			features:     .on
		}
		'{"parserOptions": {"svelteFeatures": {"runes": 1}}}':                                                           svelte.ParseOptions{
			features_set: true
		}
		'{"parserOptions": {"svelteFeatures": {"runes": null}}}':                                                        svelte.ParseOptions{}
		'{"parserOptions": {"svelteConfig": {"compilerOptions": {"runes": true}}}}':                                     svelte.ParseOptions{
			config: .on
		}
		'{"parserOptions": {"svelteConfig": {"compilerOptions": {"runes": "yes"}}}}':                                    svelte.ParseOptions{}
		'{"parserOptions": {"svelteConfig": {"kit": {}}}}':                                                              svelte.ParseOptions{}
	} {
		language := parse_language_options(json2.decode[json2.Any](text) or { panic(err) })
		assert svelte_parse_options(language, path) == want, text
	}
}

// with_svelte_config_runes: what a runes function of parserOptions.svelteConfig gave for a file
// (the resolver's svelteConfigRunes) is read as a runes value written there: true and false decide
// the parse, anything else is neither; the compiler takes it as a boolean.
fn test_with_svelte_config_runes() {
	language := parse_language_options(json2.decode[json2.Any]('{"parserOptions": {"svelteConfig": {"compilerOptions": {}}}}') or {
		panic(err)
	})
	path := @FILE
	assert svelte_parse_options(language, path) == svelte.ParseOptions{}
	for text, want in {
		'true':  svelte.RunesMode.on
		'false': .off
		'"yes"': .unknown
		'0':     .unknown
	} {
		value := json2.decode[json2.Any](text) or { panic(err) }
		got := language.with_svelte_config_runes(value)
		assert svelte_parse_options(got, path) == svelte.ParseOptions{
			config: want
		}, text
		assert svelte_config_of(got, path).runes == if text in ['false', '0'] { 0 } else { 1 }, text
	}
	// svelteFeatures.runes still wins.
	features := parse_language_options(json2.decode[json2.Any]('{"parserOptions": {"svelteFeatures": {"runes": false}, "svelteConfig": {"compilerOptions": {}}}}') or {
		panic(err)
	})
	assert svelte_parse_options(features.with_svelte_config_runes(json2.Any(true)), path) == svelte.ParseOptions{
		features_set: true
		features:     .off
	}
}
