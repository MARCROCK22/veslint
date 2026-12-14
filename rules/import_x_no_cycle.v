module rules

import importx
import json2
import math
import time

// Port of the `import-x/no-cycle` rule of eslint-plugin-import-x 4.20.1, with its options.

const ix_no_cycle_messages = {
	'cycle':       'Dependency cycle detected'
	'cycleSource': 'Dependency cycle via "{{source}}"'
	'error':       ix_resolve_error
}

struct IxNoCycle {
	visitor         IxVisitorOptions
	max_depth       f64
	ignore_external bool
	allow_dynamic   bool
	include_types   bool
}

fn ix_no_cycle_options(options []json2.Any) !IxNoCycle {
	o := option_object(import_x_no_cycle, options, ['commonjs', 'amd', 'esmodule', 'ignore', 'maxDepth',
		'ignoreExternal', 'allowUnsafeDynamicCyclicDependency', 'includeTypes'])!
	// JSON has no `Infinity`: the one of a configuration comes as null.
	depth := o.values['maxDepth'] or { json2.Any(json2.null) }
	return IxNoCycle{
		visitor:         ix_visitor_options(o, IxVisitorOptions{})!
		max_depth:       if depth is json2.Null || (depth is string && depth == '∞') {
			math.inf(1)
		} else {
			ix_number(o, 'maxDepth', 0)!
		}
		ignore_external: o.bool_value('ignoreExternal')!
		allow_dynamic:   o.bool_value('allowUnsafeDynamicCyclicDependency')!
		include_types:   o.bool_value('includeTypes')!
	}
}

// IxCycleStep is a module on the way from the file: the declaration of the step before that names it.
struct IxCycleStep {
	number int
	from   int
	depth  int
	via    &importx.ImportDeclaration = unsafe { nil }
}

// IxCycles looks for the ways back to a file.
struct IxCycles {
	o IxNoCycle
mut:
	modules IxModules
	graph   &importx.ModuleGraph
	own     int
	// traversed are the modules seen for another import of the file, by their number.
	traversed []bool
	external  map[string]bool
}

fn (mut s IxCycles) ignores(name string) bool {
	if !s.o.ignore_external {
		return false
	}
	return s.external[name] or {
		path := s.modules.path(name)
		found := s.modules.resolver.is_external_module(name, path, s.modules.file)
		s.external[name] = found
		found
	}
}

fn (mut s IxCycles) is_traversed(number int) bool {
	for s.traversed.len < s.graph.count() {
		s.traversed << false
	}
	return s.traversed[number]
}

// way_back is the route from a module to the file, none without one.
fn (mut s IxCycles) way_back(first int) ?[]string {
	s.traversed[first] = true
	mut steps := [IxCycleStep{
		number: first
		from:   -1
	}]
	for i := 0; i < steps.len; i++ {
		step := steps[i]
		for link in s.graph.links(step.number) {
			if s.is_traversed(link.number) {
				continue
			}
			mut via := unsafe { &importx.ImportDeclaration(nil) }
			for declaration in link.declarations {
				if !s.ignores(declaration.specifier)
					&& (s.o.include_types || !declaration.types_only)
					&& !(s.o.allow_dynamic && declaration.dynamic) {
					via = unsafe { declaration }
					break
				}
			}
			if via == unsafe { nil } {
				continue
			}
			if link.number == s.own {
				// The modules left may still be imported somewhere else in the file.
				for pending in steps[i + 1..] {
					s.traversed[pending.number] = false
				}
				mut route := []string{}
				for at := i; steps[at].from >= 0; at = steps[at].from {
					route << '${steps[at].via.specifier}:${steps[at].via.line}'
				}
				return route.reverse()
			}
			if f64(step.depth + 1) < s.o.max_depth {
				s.traversed[link.number] = true
				steps << IxCycleStep{
					number: link.number
					from:   i
					depth:  step.depth + 1
					via:    via
				}
			}
		}
	}
	return none
}

fn (mut c Checker) lint_import_x_no_cycle(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	o := ix_no_cycle_options(c.rule_options(import_x_no_cycle))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	sources := c.ix_sources(t, o.visitor)
	if sources.len == 0 {
		return findings
	}
	mut modules := c.ix_modules_of(abs_path) or { return findings }
	mut graph := modules.modules_graph()
	mut s := IxCycles{
		o:       o
		modules: modules
		graph:   graph
		own:     graph.number(abs_path)
	}
	for source in sources {
		stats.checked++
		if s.ignores(source.value)
			|| (o.allow_dynamic && t.typ(source.importer) == .import_expression)
			|| (!o.include_types && ix_is_erased(t, source.importer)) {
			continue
		}
		info := s.modules.info(source.value) or { continue }
		number := graph.number(info.path)
		if number == s.own || s.is_traversed(number) {
			continue
		}
		route := s.way_back(number) or { continue }
		findings << if route.len > 0 {
			Finding{
				stmt:       c.es_tree_position(t, source.importer)
				message_id: 'cycleSource'
				data:       {
					'source': route.join('=>')
				}
			}
		} else {
			Finding{
				stmt:       c.es_tree_position(t, source.importer)
				message_id: 'cycle'
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return s.modules.finish(findings)
}
