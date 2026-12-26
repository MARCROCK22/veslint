module rules

import json2
import time

// Port of the `react/jsx-no-script-url` rule of eslint-plugin-react 7.37.5: the address of a link is
// not a `javascript:` one.

const rjsu_messages = {
	'noScriptURL': 'A future version of React will block javascript: URLs as a security precaution. Use event handlers instead if you can. If you need to generate unsafe HTML, try using dangerouslySetInnerHTML instead.'
}

struct RjsuOptions {
	components    map[string][]string // the props with the address of each component
	from_settings bool
}

fn rjsu_check_options(options []json2.Any) ! {
	rjsu_options(options)!
}

// rjsu_options reads `[components, { includeFromSettings }]`, or only the object.
fn rjsu_options(options []json2.Any) !RjsuOptions {
	mut components := map[string][]string{}
	mut rest := unsafe { options }
	if options.len > 0 && options[0] is []json2.Any {
		for item in options[0].as_array() {
			o := option_object(react_jsx_no_script_url, [item], ['name', 'props'])!
			components[rea_json_string(o.values['name'] or { json2.Any('') })] = o.string_list('props')!
		}
		rest = options[1..]
	}
	o := option_object(react_jsx_no_script_url, rest, if rest.len > 0 {
		rest[0].as_map().keys()
	} else {
		[]string{}
	})!
	return RjsuOptions{
		components:    components
		from_settings: o.bool_value('includeFromSettings')!
	}
}

// rjsu_is_script tests isJavaScriptProtocol: `javascript:` in any case, after control characters and
// spaces and with line ends and tabs between its letters.
fn rjsu_is_script(url string) bool {
	mut i := 0
	for i < url.len && url[i] <= ` ` {
		i++
	}
	for k, letter in 'javascript:' {
		for k > 0 && i < url.len && url[i] in [`\r`, `\n`, `\t`] {
			i++
		}
		if i >= url.len || url[i..i + 1].to_lower_ascii()[0] != letter {
			return false
		}
		i++
	}
	return true
}

fn (mut c Checker) lint_react_jsx_no_script_url(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	options := rjsu_options(c.rule_options(react_jsx_no_script_url))!
	t := c.es_tree(root, abs_path) or { return [] }
	sw := time.new_stopwatch()
	mut links := {
		'a': ['href']
	}
	if options.from_settings {
		links = c.rea_link_components('linkComponents', 'a', 'linkAttribute', 'href')
	}
	for name, props in options.components {
		links[name] = props
	}
	mut findings := []Finding{}
	for step in t.steps() {
		node := step.node
		if step.leave || rea_typ(t, node) != .jsx_attribute {
			continue
		}
		stats.checked++
		name := rh_name(t, rh_child(t, node, .name))
		element := rh_name(t, rh_child(t, t.nodes[node].parent, .name))
		if name == '' || element == '' || name !in links[element] {
			continue
		}
		value := rh_child(t, node, .value)
		if rea_typ(t, value) == .literal && rjsu_is_script(rea_string_value(t, value) or { '' }) {
			findings << Finding{
				stmt:       c.es_tree_position(t, node)
				message_id: 'noScriptURL'
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
