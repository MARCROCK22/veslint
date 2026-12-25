module rules

import os

// The configurations of PostCSS with which it has nothing to run, as postcss-load-config 3.1.4 reads
// them: with any other, veslint leaves the <style> out.
fn test_postcss_config_without_plugins() {
	cases := {
		'.postcssrc':         {
			'{}':                                   true
			'{"plugins": {}}':                      true
			'{"plugins": []}':                      true
			'{"plugins": {"autoprefixer": false}}': true
			'{"plugins": {"autoprefixer": {}}}':    false
			'{"plugins": ["autoprefixer"]}':        false
			'{"plugins": [false, null]}':           true
			'{"plugins": null, "map": false}':      true
			'{"parser": "postcss-scss"}':           false
			'{"parser": "", "syntax": null}':       true
			'plugins:\n  autoprefixer: {}\n':       false
		}
		'package.json':       {
			'{"postcss": {}}':                     true
			'{"postcss": {"plugins": {"a": {}}}}': false
		}
		'postcss.config.cjs': {
			'module.exports = {};\n':                                                 true
			"'use strict';\n/** @type {any} */\nmodule.exports = { plugins: [] }":    true
			"const a = require('autoprefixer');\nmodule.exports = { plugins: [a] };": false
			'module.exports = { plugins: [false] };':                                 true
			'module.exports = { plugins: { a: false } };':                            true
			'module.exports = { plugins: { a: {} } };':                               false
			"module.exports = { syntax: 'postcss-scss' };":                           false
			'module.exports = () => ({ plugins: [] });':                              false
			'module.exports = null;':                                                 true
			'module.exports = { ...require("./a") };':                                false
			'if (a) module.exports = {};':                                            false
		}
		'postcss.config.js':  {
			'module.exports = {};':                                   true
			'export default { plugins: [] };':                        true
			'export default { plugins: [a()] };':                     false
			'const config = { map: false };\nexport default config;': true
		}
		'postcss.config.ts':  {
			'export default {};': false
		}
	}
	root := os.join_path(os.vtmp_dir(), 'veslint_postcss_${os.getpid()}')
	defer {
		os.rmdir_all(root) or {}
	}
	below := os.join_path(root, 'a', 'b')
	os.mkdir_all(below)!
	for name, texts in cases {
		for text, expected in texts {
			path := os.join_path(root, name)
			os.write_file(path, text)!
			assert svpc_config_without_plugins(below) == expected, '${name}: ${text}'
			os.rm(path)!
		}
	}
}

// The nearest directory wins, and in one the order of the names; an empty file, and a package.json
// without `postcss`, are no configuration.
fn test_postcss_config_search() {
	root := os.join_path(os.vtmp_dir(), 'veslint_postcss_search_${os.getpid()}')
	defer {
		os.rmdir_all(root) or {}
	}
	below := os.join_path(root, 'a')
	os.mkdir_all(below)!
	plugins := 'module.exports = { plugins: { a: {} } };'
	os.write_file(os.join_path(root, 'postcss.config.cjs'), plugins)!
	assert !svpc_config_without_plugins(below)
	os.write_file(os.join_path(below, 'package.json'), '{"name": "a"}')!
	assert !svpc_config_without_plugins(below)
	os.write_file(os.join_path(below, '.postcssrc'), ' \n')!
	assert !svpc_config_without_plugins(below)
	os.write_file(os.join_path(below, '.postcssrc.json'), '{}')!
	assert svpc_config_without_plugins(below)
	os.write_file(os.join_path(below, 'postcss.config.js'), plugins)!
	assert svpc_config_without_plugins(below)
	os.write_file(os.join_path(below, 'package.json'), '{"postcss": {"plugins": {"a": {}}}}')!
	assert !svpc_config_without_plugins(below)
}
