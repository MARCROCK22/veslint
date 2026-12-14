module rules

import time

// Port of the `react/no-deprecated` rule of eslint-plugin-react 7.37.5: what React has deprecated is
// not used.

const rnde_messages = {
	'deprecated': '{{oldMethod}} is deprecated since React {{version}}{{newMethod}}{{refs}}'
}

const rnde_modules = {
	'react':             ['React']
	'react-addons-perf': ['ReactPerf', 'Perf']
	'react-dom':         ['ReactDOM']
	'react-dom/server':  ['ReactDOMServer']
}

struct RndeMethod {
	major       int
	minor       int
	replacement string // what to use, '' for nothing
	refs        string
}

const rnde_codemod = 'Use https://github.com/reactjs/react-codemod#rename-unsafe-lifecycles to automatically update your components.'

// rnde_deprecated is getDeprecated; `$` is the pragma.
const rnde_deprecated = {
	'\$.renderComponent':                  RndeMethod{0, 12, '\$.render', ''}
	'\$.renderComponentToString':          RndeMethod{0, 12, '\$.renderToString', ''}
	'\$.renderComponentToStaticMarkup':    RndeMethod{0, 12, '\$.renderToStaticMarkup', ''}
	'\$.isValidComponent':                 RndeMethod{0, 12, '\$.isValidElement', ''}
	'\$.PropTypes.component':              RndeMethod{0, 12, '\$.PropTypes.element', ''}
	'\$.PropTypes.renderable':             RndeMethod{0, 12, '\$.PropTypes.node', ''}
	'\$.isValidClass':                     RndeMethod{0, 12, '', ''}
	'this.transferPropsTo':                RndeMethod{0, 12, 'spread operator ({...})', ''}
	'\$.addons.classSet':                  RndeMethod{0, 13, 'the npm module classnames', ''}
	'\$.addons.cloneWithProps':            RndeMethod{0, 13, '\$.cloneElement', ''}
	'\$.render':                           RndeMethod{0, 14, 'ReactDOM.render', ''}
	'\$.unmountComponentAtNode':           RndeMethod{0, 14, 'ReactDOM.unmountComponentAtNode', ''}
	'\$.findDOMNode':                      RndeMethod{0, 14, 'ReactDOM.findDOMNode', ''}
	'\$.renderToString':                   RndeMethod{0, 14, 'ReactDOMServer.renderToString', ''}
	'\$.renderToStaticMarkup':             RndeMethod{0, 14, 'ReactDOMServer.renderToStaticMarkup', ''}
	'\$.addons.LinkedStateMixin':          RndeMethod{15, 0, '', ''}
	'ReactPerf.printDOM':                  RndeMethod{15, 0, 'ReactPerf.printOperations', ''}
	'Perf.printDOM':                       RndeMethod{15, 0, 'Perf.printOperations', ''}
	'ReactPerf.getMeasurementsSummaryMap': RndeMethod{15, 0, 'ReactPerf.getWasted', ''}
	'Perf.getMeasurementsSummaryMap':      RndeMethod{15, 0, 'Perf.getWasted', ''}
	'\$.createClass':                      RndeMethod{15, 5, 'the npm module create-react-class', ''}
	'\$.addons.TestUtils':                 RndeMethod{15, 5, 'ReactDOM.TestUtils', ''}
	'\$.PropTypes':                        RndeMethod{15, 5, 'the npm module prop-types', ''}
	'\$.DOM':                              RndeMethod{15, 6, 'the npm module react-dom-factories', ''}
	'componentWillMount':                  RndeMethod{16, 9, 'UNSAFE_componentWillMount', 'https://reactjs.org/docs/react-component.html#unsafe_componentwillmount. ' + rnde_codemod}
	'componentWillReceiveProps':           RndeMethod{16, 9, 'UNSAFE_componentWillReceiveProps', 'https://reactjs.org/docs/react-component.html#unsafe_componentwillreceiveprops. ' + rnde_codemod}
	'componentWillUpdate':                 RndeMethod{16, 9, 'UNSAFE_componentWillUpdate', 'https://reactjs.org/docs/react-component.html#unsafe_componentwillupdate. ' + rnde_codemod}
	'ReactDOM.render':                     RndeMethod{18, 0, 'createRoot', 'https://reactjs.org/link/switch-to-createroot'}
	'ReactDOM.hydrate':                    RndeMethod{18, 0, 'hydrateRoot', 'https://reactjs.org/link/switch-to-createroot'}
	'ReactDOM.unmountComponentAtNode':     RndeMethod{18, 0, 'root.unmount', 'https://reactjs.org/link/switch-to-createroot'}
	'ReactDOMServer.renderToNodeStream':   RndeMethod{18, 0, 'renderToPipeableStream', 'https://reactjs.org/docs/react-dom-server.html#rendertonodestream'}
}

struct RndeState {
	f &ReaFile
mut:
	reports []RndeReport
}

struct RndeReport {
	node   int
	method string
	entry  RndeMethod
}

// check is checkDeprecation.
fn (mut s RndeState) check(node int, method string) {
	// A pragma of the file takes the place of the `$` of the table, and a later key of an earlier one.
	mut key := method
	if method.starts_with('\$.') && s.f.pragma != '\$' {
		return
	}
	if method !in rnde_deprecated && method.starts_with(s.f.pragma + '.') {
		key = '\$' + method[s.f.pragma.len..]
	}
	entry := rnde_deprecated[key] or { return }
	if s.f.version_at_least(entry.major, entry.minor, 0) {
		s.reports << RndeReport{node, method, entry}
	}
}

// module_name is getReactModuleName, '' for none.
fn (s &RndeState) module_name(init int) string {
	t := s.f.t
	arguments := t.list(init, .arguments) or { []int{} }
	source := if arguments.len > 0 { rea_string_value(t, arguments[0]) or { '' } } else { '' }
	name := rh_name(t, init)
	for key, module_names in rnde_modules {
		if key == source {
			return module_names[0]
		}
		if name in module_names {
			return name
		}
	}
	return ''
}

fn (mut s RndeState) enter(node int) {
	t := s.f.t
	match rea_typ(t, node) {
		.member_expression {
			s.check(node, s.f.text(node))
		}
		.import_declaration {
			reported_names := rnde_modules[rea_string_value(t, rh_child(t, node, .source)) or { '' }] or {
				return
			}
			for specifier in t.list(node, .specifiers) or { []int{} } {
				s.check(specifier, '${reported_names[0]}.${rh_name(t, rh_child(t, specifier, .imported))}')
			}
		}
		.variable_declarator {
			id := rh_child(t, node, .id)
			if rea_typ(t, id) != .object_pattern {
				return
			}
			name := s.module_name(rh_child(t, node, .init))
			if name == '' {
				return
			}
			for property in t.list(id, .properties) or { []int{} } {
				s.check(property, '${name}.${rh_name(t, rh_child(t, property, .key))}')
			}
		}
		.class_declaration, .class_expression, .object_expression {
			if !s.f.is_es5_component(node) && !s.f.is_es6_component(node) {
				return
			}
			for property in rea_component_properties(t, node) {
				key := rea_name_node(t, property)
				s.check(if key >= 0 { key } else { node }, rea_property_name(t, property))
			}
		}
		else {}
	}
}

fn (mut c Checker) lint_react_no_deprecated(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	f := c.rea_file(root, abs_path) or { return [] }
	sw := time.new_stopwatch()
	mut s := RndeState{
		f: f
	}
	for step in f.t.steps() {
		if !step.leave {
			stats.checked++
			s.enter(step.node)
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return s.reports.map(Finding{
		stmt:       c.es_tree_position(f.t, it.node)
		message_id: 'deprecated'
		data:       {
			'oldMethod': it.method
			'version':   '${it.entry.major}.${it.entry.minor}.0'
			'newMethod': if it.entry.replacement == '' {
				''
			} else {
				', use ' + it.entry.replacement.replace('\$', f.pragma) + ' instead'
			}
			'refs':      if it.entry.refs == '' { '' } else { ', see ' + it.entry.refs }
		}
	})
}
