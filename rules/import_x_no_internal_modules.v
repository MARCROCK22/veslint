module rules

import globs
import json2
import time

// Port of the `import-x/no-internal-modules` rule of eslint-plugin-import-x 4.20.4, with its options.

const ix_no_internal_modules_messages = {
	'noAllowed': 'Reaching to "{{importPath}}" is not allowed.'
	'error':     ix_resolve_error
}

struct IxNoInternalModules {
	allow  []string
	forbid []string
	// forbids: the option has a `forbid`, also an empty one.
	forbids bool
}

fn ix_no_internal_modules_options(options []json2.Any) !IxNoInternalModules {
	o := option_object(import_x_no_internal_modules, options, ['allow', 'forbid'])!
	return IxNoInternalModules{
		allow:   o.string_list('allow')!
		forbid:  o.string_list('forbid')!
		forbids: 'forbid' in o.values
	}
}

// ix_steps ports toSteps: the names of a path without `.`, and without the ones `..` takes back.
fn ix_steps(path string) []string {
	mut out := []string{}
	for step in path.replace('\\', '/').split('/') {
		if step == '..' {
			if out.len > 0 {
				out.pop()
			}
		} else if step != '' && step != '.' {
			out << step
		}
	}
	return out
}

// IxReach is a pattern of the options: an alternative that ends in `/**` also matches its directory.
struct IxReach {
	glob globs.Minimatch
	dirs []globs.Minimatch
}

// ix_reaches ports toMatchers.
fn ix_reaches(patterns []string) ![]IxReach {
	mut out := []IxReach{}
	for pattern in patterns {
		if pattern == '' {
			continue
		}
		mut dirs := []globs.Minimatch{}
		for alternative in globs.glob_set(pattern) {
			mut dir := alternative
			for dir.ends_with('/**') {
				dir = dir[..dir.len - 3]
			}
			if dir != alternative {
				dirs << globs.new_minimatch(dir, globs.MinimatchOptions{
					dot:       true
					nocomment: true
					nonegate:  true
				})!
			}
		}
		out << IxReach{
			glob: globs.new_minimatch(pattern, globs.MinimatchOptions{ dot: true })!
			dirs: dirs
		}
	}
	return out
}

fn (r &IxReach) matches(path string) bool {
	in_dir := r.dirs.any(it.matches(path))
	if r.glob.is_negated() {
		return path != '' && r.glob.matches(path) && !in_dir
	}
	return in_dir || r.glob.matches(path)
}

fn ix_reaches_any(reaches []IxReach, path string) bool {
	return reaches.any(it.matches(path))
}

fn (mut c Checker) lint_import_x_no_internal_modules(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	o := ix_no_internal_modules_options(c.rule_options(import_x_no_internal_modules))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	mut modules := c.ix_modules_of(abs_path) or { return findings }
	reaches := ix_reaches(if o.forbids { o.forbid } else { o.allow })!
	for source in c.ix_sources(t, IxVisitorOptions{ commonjs: true }) {
		stats.checked++
		path := modules.path(source.value)
		if modules.kind_at(source.value, path) !in [.parent, .index, .sibling, .external, .internal] {
			continue
		}
		steps := ix_steps(source.value)
		if !o.forbids && steps.filter(!it.starts_with('@')).len <= 1 {
			continue
		}
		written := steps.join('/')
		mut reached := ix_reaches_any(reaches, written) || ix_reaches_any(reaches, '/' + written)
		if o.forbids {
			reached = reached
				|| (path != '' && ix_reaches_any(reaches, path.replace('\\', '/')))
		} else {
			// What is not found is not told.
			reached = !reached && path != '' && !ix_reaches_any(reaches, path.replace('\\', '/'))
		}
		if reached {
			findings << c.ix_source_finding(t, source.source, 'noAllowed', {
				'importPath': source.value
			})
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return modules.finish(findings)
}
