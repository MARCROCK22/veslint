module browserslist

import math
import os

// The kinds of queries of browserslist (QUERIES) and the versions each selects.

const op_mob_blink_first = 14

struct QueryKind {
	name    string
	pattern string
	groups  []string
}

// query_kinds are QUERIES, in its order: the first whose regular expression matches is the one. They
// match the query in lower case instead of ignoring case, which is slow to compile.
fn query_kinds() []QueryKind {
	sign := r'(>=?|<=?)\s*(\d+|\d+\.\d+|\.\d+)%'
	return [
		QueryKind{'last_major_versions', r'^last\s+(\d+)\s+major\s+versions?$', ['versions']},
		QueryKind{'last_versions', r'^last\s+(\d+)\s+versions?$', ['versions']},
		QueryKind{'last_electron_major_versions', r'^last\s+(\d+)\s+electron\s+major\s+versions?$', [
			'versions',
		]},
		QueryKind{'last_node_major_versions', r'^last\s+(\d+)\s+node\s+major\s+versions?$', [
			'versions',
		]},
		QueryKind{'last_browser_major_versions', r'^last\s+(\d+)\s+(\w+)\s+major\s+versions?$', [
			'versions',
			'browser',
		]},
		QueryKind{'last_electron_versions', r'^last\s+(\d+)\s+electron\s+versions?$', ['versions']},
		QueryKind{'last_node_versions', r'^last\s+(\d+)\s+node\s+versions?$', ['versions']},
		QueryKind{'last_browser_versions', r'^last\s+(\d+)\s+(\w+)\s+versions?$', [
			'versions',
			'browser',
		]},
		QueryKind{'unreleased_versions', r'^unreleased\s+versions$', []},
		QueryKind{'unreleased_electron_versions', r'^unreleased\s+electron\s+versions?$', []},
		QueryKind{'unreleased_browser_versions', r'^unreleased\s+(\w+)\s+versions?$', ['browser']},
		QueryKind{'last_years', r'^last\s+((\d+\.)?\d+)\s+years?$', ['years']},
		QueryKind{'since', r'^since\s+(\d+)$', ['year']},
		QueryKind{'since', r'^since\s+(\d+)-(\d+)$', [
			'year',
			'month',
		]},
		QueryKind{'since', r'^since\s+(\d+)-(\d+)-(\d+)$', [
			'year',
			'month',
			'day',
		]},
		QueryKind{'baseline', r'^baseline\s+(?!\s)(?:(\d+)|(newly|widely)\s+(?!\s)available(?:\s+(?!\s)on\s+(?!\s)(\d{4}-\d{2}-\d{2}))?)?(\s+(?!\s)with\s+(?!\s)downstream)?(\s+(?!\s)including\s+(?!\s)kaios)?$', [
			'year',
			'availability',
			'date',
			'downstream',
			'kaios',
		]},
		QueryKind{'popularity', '^' + sign + r'$', [
			'sign',
			'popularity',
		]},
		QueryKind{'popularity_in_my_stats', '^' + sign + r'\s+in\s+my\s+stats$', [
			'sign',
			'popularity',
		]},
		QueryKind{'popularity_in_config_stats', '^' + sign + r'\s+in\s+(\S+)\s+stats$', [
			'sign',
			'popularity',
			'config',
		]},
		QueryKind{'popularity_in_place', '^' + sign + r'\s+in\s+((alt-)?\w\w)$', [
			'sign',
			'popularity',
			'place',
		]},
		QueryKind{'cover', r'^cover\s+(\d+|\d+\.\d+|\.\d+)%$', ['coverage']},
		QueryKind{'cover', r'^cover\s+(\d+|\d+\.\d+|\.\d+)%\s+in\s+(my\s+stats|(alt-)?\w\w)$', [
			'coverage',
			'place',
		]},
		QueryKind{'cover', r'^cover\s+(\d+|\d+\.\d+|\.\d+)%\s+in\s+(\S+)\s+stats$', [
			'coverage',
			'config',
		]},
		QueryKind{'supports', r'^(?:(fully|partially)\s+)?supports\s+([\w-]+)$', [
			'type',
			'feature',
		]},
		QueryKind{'electron_range', r'^electron\s+([\d.]+)\s*-\s*([\d.]+)$', [
			'from',
			'to',
		]},
		QueryKind{'node_range', r'^node\s+([\d.]+)\s*-\s*([\d.]+)$', [
			'from',
			'to',
		]},
		QueryKind{'browser_range', r'^(\w+)\s+([\d.]+)\s*-\s*([\d.]+)$', [
			'browser',
			'from',
			'to',
		]},
		QueryKind{'electron_ray', r'^electron\s*(>=?|<=?)\s*([\d.]+)$', [
			'sign',
			'version',
		]},
		QueryKind{'node_ray', r'^node\s*(>=?|<=?)\s*([\d.]+)$', [
			'sign',
			'version',
		]},
		QueryKind{'browser_ray', r'^(\w+)\s*(>=?|<=?)\s*([\d.]+|esr)$', [
			'browser',
			'sign',
			'version',
		]},
		QueryKind{'firefox_esr', r'^(firefox|ff|fx)\s+esr$', []},
		QueryKind{'opera_mini_all', r'^(operamini|op_mini)\s+all$', []},
		QueryKind{'electron_version', r'^electron\s+([\d.]+)$', ['version']},
		QueryKind{'node_version', r'^node\s+(\d+)$', ['version']},
		QueryKind{'node_version', r'^node\s+(\d+\.\d+)$', ['version']},
		QueryKind{'node_version', r'^node\s+(\d+\.\d+\.\d+)$', ['version']},
		QueryKind{'current_node', r'^current\s+node$', []},
		QueryKind{'maintained_node', r'^maintained\s+node\s+versions$', []},
		QueryKind{'phantomjs_1_9', r'^phantomjs\s+1\.9$', []},
		QueryKind{'phantomjs_2_1', r'^phantomjs\s+2\.1$', []},
		QueryKind{'browser_version', r'^(\w+)\s+(tp|[\d.]+)$', [
			'browser',
			'version',
		]},
		QueryKind{'browserslist_config', r'^browserslist\s+config$', []},
		QueryKind{'extends', r'^extends\s+(?!\s)(.+)$', ['config']},
		QueryKind{'defaults', r'^defaults$', []},
		QueryKind{'dead', r'^dead$', []},
	]
}

fn prefixed(name string, versions []string) []string {
	return versions.map('${name} ${it}')
}

// last_items ports lastItems.
fn last_items(list []string, count f64) []string {
	if !(count > 0) {
		return []
	}
	return if count >= f64(list.len) { list } else { list[list.len - int(count)..].clone() }
}

fn major_of(version string) f64 {
	return parse_int(version.all_before('.'))
}

// major_versions ports getMajorVersions.
fn major_versions(released []string, count f64) []string {
	if released.len == 0 || !(count > 0) {
		return []
	}
	mut majors := []f64{}
	for version in released {
		major := major_of(version)
		if major !in majors {
			majors << major
		}
	}
	// Without so many, or when the last of them is no number, all of them.
	if count > f64(majors.len) {
		return released
	}
	minimum := majors[majors.len - int(count)]
	if minimum == 0 || math.is_nan(minimum) {
		return released
	}
	mut from := released.len
	for from > 0 && !(minimum > major_of(released[from - 1])) {
		from--
	}
	return released[from..].clone()
}

// filter_jumps ports filterJumps: the browsers whose versions jump from an old one to the latest.
fn (db &Database) filter_jumps(list []string, name string, count f64, ctx &Context) []string {
	jump := match name {
		'android' {
			if ctx.mobile_to_desktop {
				return list
			}
			released := db.browsers['chrome'].released
			released.len - released.index(android_evergreen_first)
		}
		'op_mob' {
			int(major_of(db.browsers['op_mob'].released.last())) - op_mob_blink_first + 1
		}
		else {
			return list
		}
	}
	keep := if count <= f64(jump) { f64(1) } else { count + 1 - f64(jump) }
	return last_items(list, keep)
}

fn (db &Database) check_name(name string, ctx &Context) !Browser {
	return db.by_name(name, ctx) or { return error('Unknown browser ${name}') }
}

// all_browsers are the browsers of the queries that do not name one.
fn (db &Database) all_browsers(ctx &Context) []Browser {
	mut out := []Browser{}
	for name in db.agents {
		out << db.by_name(name, ctx) or { continue }
	}
	return out
}

fn (db &Database) released_since(since f64, ctx &Context) []string {
	until := if ctx.has_now { f64(ctx.now_ms) / 1000 } else { math.inf(1) }
	mut out := []string{}
	for browser in db.all_browsers(ctx) {
		for release in browser.dates {
			if release.known && release.date >= since / 1000 && release.date <= until {
				out << browser.name + ' ' + release.version
			}
		}
	}
	return out
}

// is_beyond ports the functions of generateFilter.
fn is_beyond(sign string, version string, bound string) bool {
	// The end of a range for a lower bound, its start for an upper one.
	low := parse_float(version)
	high := latest_float(version)
	return match sign {
		'>' { high > latest_float(bound) }
		'>=' { high >= latest_float(bound) }
		'<' { low < parse_float(bound) }
		else { low <= parse_float(bound) }
	}
}

fn latest_float(version string) f64 {
	parts := version.split('-')
	return parse_float(if parts.len > 1 && parts[1] != '' { parts[1] } else { version })
}

// is_semver_beyond ports the functions of generateSemverFilter.
fn is_semver_beyond(sign string, version string, bound string) bool {
	order := compare_semver(version, bound)
	return match sign {
		'>' { order > 0 }
		'>=' { order >= 0 }
		'<' { order < 0 }
		else { order <= 0 }
	}
}

fn compare_semver(a string, b string) int {
	left := a.split('.')
	right := b.split('.')
	for i in 0 .. 3 {
		mut x := if i < left.len { parse_int(left[i]) } else { f64(0) }
		mut y := if i < right.len { parse_int(right[i]) } else { f64(0) }
		if i > 0 {
			x = if math.is_nan(x) { 0 } else { x }
			y = if math.is_nan(y) { 0 } else { y }
		}
		order := compare_numbers(x, y)
		if order != 0 {
			return order
		}
	}
	return 0
}

// compare_loose ports compareSemverLoose: a bound without a minor version is any of them.
fn compare_loose(version string, bound string) int {
	left := version.split('.')
	right := bound.split('.')
	major := parse_int(left[0])
	major_bound := parse_int(right[0])
	if major != major_bound {
		return if major < major_bound { -1 } else { 1 }
	}
	if right.len < 2 {
		return 0
	}
	minor := if left.len > 1 { parse_int(left[1]) } else { math.nan() }
	minor_bound := parse_int(right[1])
	if minor != minor_bound {
		return if minor < minor_bound { -1 } else { 1 }
	}
	return 0
}

// normalize_electron ports normalizeElectron: without a patch version.
fn normalize_electron(version string) string {
	parts := version.split('.')
	return if parts.len == 3 { parts[..2].join('.') } else { version }
}

fn (db &Database) is_electron_version(version string) bool {
	if !version.contains('.') {
		return db.electron.any(parse_int(it.version) == parse_int(version))
	}
	normalized := normalize_electron(version)
	return db.electron.any(it.version == normalized)
}

fn (db &Database) electron_range(from string, to string) []string {
	return db.electron.filter(compare_loose(it.version, from) >= 0 && compare_loose(it.version, to) <= 0).map('chrome ' + it.chrome)
}

// is_versions_match ports isVersionsMatch.
fn is_versions_match(a string, b string) bool {
	return (a + '.').starts_with(b + '.')
}

// node_version ports `process.versions.node`: the one of the `node` of the PATH, as ESLint would run
// on it.
pub fn (mut db Database) node_version() !string {
	if db.node_result == '' {
		result := os.exec(['node', '-p', 'process.versions.node'])
		if result.exit_code != 0 || result.output.trim_space() == '' {
			return error('there is no node')
		}
		db.node_result = result.output.trim_space()
	}
	return db.node_result
}

// filter_usage ports filterUsage.
fn filter_usage(usage &Usage, sign string, popularity f64) []string {
	mut out := []string{}
	for index, name in usage.names {
		value := usage.values[index]
		selected := match sign {
			'<' { value < popularity }
			'<=' { value <= popularity }
			'>' { value > popularity }
			else { value >= popularity }
		}
		if selected {
			out << name
		}
	}
	return out
}

// usage_of is the table a `cover` or a popularity query is about.
fn (mut db Database) usage_of(node &Node, ctx &Context) !Usage {
	if config := node.values['config'] {
		return db.usage_of_config(config)!
	}
	mut place := node.values['place'] or {
		if node.kind != 'popularity_in_my_stats' {
			return db.global
		}
		'my stats'
	}
	place = place.to_lower_ascii()
	if place.starts_with('my') && place.ends_with('stats') {
		if !ctx.has_custom {
			return error('Custom usage statistics was not provided')
		}
		return ctx.custom
	}
	return db.region(if place.len == 2 { place.to_upper_ascii() } else { place })!
}

struct Rank {
	index int
	value f64
}

// cover ports coverQuery: the most used versions, until they are so many people.
fn cover(usage &Usage, coverage f64) []string {
	mut ranks := []Rank{cap: usage.names.len}
	for index, value in usage.values {
		ranks << Rank{index, if math.is_nan(value) { 0 } else { value }}
	}
	// Stable, as the one of JavaScript.
	ranks.sort_with_compare(fn (a &Rank, b &Rank) int {
		return if a.value != b.value {
			if a.value > b.value { -1 } else { 1 }
		} else {
			a.index - b.index
		}
	})
	mut covered := f64(0)
	mut out := []string{}
	for rank in ranks {
		if rank.value == 0 {
			break
		}
		covered += rank.value
		out << usage.names[rank.index]
		if covered >= coverage {
			break
		}
	}
	return out
}

// select_query ports the `select` of each kind.
fn (mut db Database) select_query(node Node, ctx &Context) ![]string {
	count := (node.values['versions'] or { '' }).f64()
	version := node.values['version'] or { '' }
	sign := node.values['sign'] or { '' }
	from := node.values['from'] or { '' }
	to := node.values['to'] or { '' }
	named := node.values['browser'] or { '' }
	match node.kind {
		'last_major_versions', 'last_versions' {
			mut out := []string{}
			for browser in db.all_browsers(ctx) {
				list := if node.kind == 'last_versions' {
					last_items(browser.released, count)
				} else {
					major_versions(browser.released, count)
				}
				out << db.filter_jumps(prefixed(browser.name, list), browser.name, count, ctx)
			}
			return out
		}
		'last_electron_major_versions' {
			versions := major_versions(db.electron.map(it.version), count)
			return db.electron.filter(it.version in versions).map('chrome ' + it.chrome)
		}
		'last_electron_versions' {
			versions := last_items(db.electron.map(it.version), count)
			return db.electron.filter(it.version in versions).map('chrome ' + it.chrome)
		}
		'last_node_major_versions' {
			return prefixed('node', major_versions(db.nodes, count))
		}
		'last_node_versions' {
			return prefixed('node', last_items(db.nodes, count))
		}
		'last_browser_major_versions', 'last_browser_versions' {
			browser := db.check_name(named, ctx)!
			list := if node.kind == 'last_browser_versions' {
				last_items(browser.released, count)
			} else {
				major_versions(browser.released, count)
			}
			return db.filter_jumps(prefixed(browser.name, list), browser.name, count, ctx)
		}
		'unreleased_versions' {
			mut out := []string{}
			for browser in db.all_browsers(ctx) {
				out << prefixed(browser.name, browser.versions.filter(it !in browser.released))
			}
			return out
		}
		'unreleased_electron_versions' {
			return []string{}
		}
		'unreleased_browser_versions' {
			browser := db.check_name(named, ctx)!
			return prefixed(browser.name, browser.versions.filter(it !in browser.released))
		}
		'last_years' {
			year := 365.259641 * 24 * 60 * 60 * 1000
			return db.released_since(f64(ctx.now_ms) - year * parse_float(node.values['years'] or { '' }),
				ctx)
		}
		'since' {
			return db.released_since(since_date(&node)!, ctx)
		}
		'baseline' {
			return db.resolve(baseline_queries(&node, ctx)!, ctx)!
		}
		'popularity', 'popularity_in_my_stats', 'popularity_in_config_stats', 'popularity_in_place' {
			usage := db.usage_of(&node, ctx)!
			return filter_usage(&usage, sign, parse_float(node.values['popularity'] or { '' }))
		}
		'cover' {
			usage := db.usage_of(&node, ctx)!
			return cover(&usage, parse_float(node.values['coverage'] or { '' }))
		}
		'supports' {
			return db.supporting(&node, ctx)!
		}
		'electron_range' {
			if !db.is_electron_version(normalize_electron(from)) || !db.is_electron_version(normalize_electron(to)) {
				return error('Unknown version of electron')
			}
			return db.electron_range(from, to)
		}
		'node_range' {
			return prefixed('node', db.nodes.filter(compare_loose(it, from) >= 0
				&& compare_loose(it, to) <= 0))
		}
		'browser_range' {
			browser := db.check_name(named, ctx)!
			start := db.normalize_version(&browser, from)
			end := db.normalize_version(&browser, to)
			low := parse_float(if start != '' { start } else { from })
			high := parse_float(if end != '' { end } else { to })
			return prefixed(browser.name, browser.released.filter(latest_float(it) >= low
				&& parse_float(it) <= high))
		}
		'electron_ray' {
			bound := normalize_electron(version)
			return db.electron.filter(is_semver_beyond(sign, it.version, bound)).map('chrome ' + it.chrome)
		}
		'node_ray' {
			return prefixed('node', db.nodes.filter(is_semver_beyond(sign, it, version)))
		}
		'browser_ray' {
			browser := db.check_name(named, ctx)!
			mut bound := version
			if version.to_lower_ascii() == 'esr' {
				alias := db.version_alias(browser.name, 'esr')
				bound = if alias != '' { alias } else { version }
			}
			if !bound.contains_any('0123456789.') {
				return error('Unknown version ${bound} of ${named}')
			}
			return prefixed(browser.name, browser.released.filter(is_beyond(sign, it, bound)))
		}
		'firefox_esr' {
			return ['firefox ' + firefox_esr]
		}
		'opera_mini_all' {
			return ['op_mini all']
		}
		'electron_version' {
			bound := normalize_electron(version)
			if !db.is_electron_version(bound) {
				return error('Unknown version ${version} of electron')
			}
			return db.electron_range(bound, bound)
		}
		'node_version' {
			matched := db.nodes.filter(is_versions_match(it, version))
			if matched.len == 0 {
				return error('Unknown version ${version} of Node.js')
			}
			return ['node ' + matched.last()]
		}
		'current_node' {
			return ['node ' + db.node_version()!]
		}
		'maintained_node' {
			mut queries := []string{}
			for line in node_schedule.split(' ') {
				fields := line.split(':')
				start := date_of_text(fields[1]) or { continue }
				end := date_of_text(fields[2]) or { continue }
				if ctx.now_ms < end && ctx.now_ms > start
					&& db.nodes.any(is_versions_match(it, fields[0])) {
					queries << 'node ' + fields[0]
				}
			}
			return db.resolve(queries, ctx)!
		}
		'phantomjs_1_9' {
			return ['safari 5']
		}
		'phantomjs_2_1' {
			return ['safari 6']
		}
		'browser_version' {
			wanted := if version.to_lower_ascii() == 'tp' { 'TP' } else { version }
			browser := db.check_name(named, ctx)!
			mut alias := db.normalize_version(&browser, wanted)
			if alias == '' {
				alias = db.normalize_version(&browser, if wanted.contains('.') {
					wanted.trim_string_right('.0')
				} else {
					wanted + '.0'
				})
			}
			if alias == '' {
				return error('Unknown version ${wanted} of ${named}')
			}
			return ['${browser.name} ${alias}']
		}
		'browserslist_config' {
			options := Options{
				...ctx.Options
				depth: ctx.level + 1
			}
			config := db.load_config(options)!
			return db.browserslist(if config.found { config.queries } else { default_queries }, options)!
		}
		'extends' {
			mut nested := *ctx
			nested.level++
			if nested.level > max_depth {
				return error('Maximum call stack size exceeded')
			}
			return db.resolve(load_queries(ctx, node.values['config'] or { '' })!, &nested)!
		}
		'defaults' {
			return db.resolve(default_queries, ctx)!
		}
		'dead' {
			return db.resolve(['Baidu >= 0', 'ie <= 11', 'ie_mob <= 11', 'bb <= 10', 'op_mob <= 12.1',
				'samsung 4'], ctx)!
		}
		else {
			return error('Unknown browser query `${node.query}`')
		}
	}
}

// supporting ports the query `supports`.
fn (db &Database) supporting(node &Node, ctx &Context) ![]string {
	feature := db.feature(node.values['feature'] or { '' })!
	partial := (node.values['type'] or { '' }).to_lower_ascii() != 'fully'
	mut out := []string{}
	for name in feature.browsers {
		browser := db.by_name(name, ctx) or { return error('Unknown browser ${name}') }
		own := db.browsers[name].versions
		flags := feature.flags[name]
		// Only what the desktop browser supports, when the latest released mobile one does.
		mut latest := `u`
		for i := browser.released.len - 1; i >= 0; i-- {
			latest = flag_of(own, flags, browser.released[i])
			if latest != `u` {
				break
			}
		}
		check_desktop := ctx.mobile_to_desktop && name in desktop_names && is_supported(latest, partial)
		desktop := if check_desktop { desktop_names[name] } else { name }
		for version in browser.versions {
			mut flag := flag_of(own, flags, version)
			if flag == `u` && check_desktop {
				flag = flag_of(db.browsers[desktop].versions, feature.flags[desktop], version)
			}
			if is_supported(flag, partial) {
				out << name + ' ' + version
			}
		}
	}
	return out
}

fn flag_of(versions []string, flags string, version string) u8 {
	index := versions.index(version)
	return if index < 0 { `u` } else { flags[index] }
}

fn is_supported(flag u8, partial bool) bool {
	return flag == `y` || (partial && flag == `a`)
}

// since_date ports sinceQuery, in milliseconds.
fn since_date(node &Node) !f64 {
	mut year := parse_int(node.values['year'] or { '' })
	month := parse_int(node.values['month'] or { '01' })
	day := parse_int(node.values['day'] or { '01' })
	if month < 1 || month > 12 || day < 1 || day > 31 || year > 275759 {
		return error('Invalid date in Browserslist query `${node.query}`')
	}
	// Date.UTC: a year of two digits is one of the last century.
	if year < 100 {
		year += 1900
	}
	days := days_from_civil(i64(year), int(month), int(day))
	_, real_month, real_day := civil_from_days(days)
	if real_month != int(month) || real_day != int(day) {
		return error('Invalid date in Browserslist query `${node.query}`')
	}
	return f64(days * day_ms)
}

// baseline_queries are the queries the one of Baseline is made of: from which version of each browser
// (getCompatibleVersions of baseline-browser-mapping).
fn baseline_queries(node &Node, ctx &Context) ![]string {
	newly := (node.values['availability'] or { '' }).to_lower_ascii() == 'newly'
	if newly && 'date' in node.values {
		return error('Using newly available with a date is not supported')
	}
	date := if year := node.values['year'] {
		last_day_of_year(year) or { return []string{} }
	} else if text := node.values['date'] {
		add_months(date_of_text(text) or { return []string{} }, -30, ctx.offset)
	} else if newly {
		add_months(add_months(ctx.now_ms, 30, ctx.offset), -30, ctx.offset)
	} else {
		add_months(ctx.now_ms, -30, ctx.offset)
	}
	first := days_from_civil(2015, 7, 29) * day_ms
	mut out := []string{}
	for line in baseline_table.split('\n') {
		fields := line.split(' ')
		is_kaios := fields[0] == 'kaios'
		if (is_kaios && 'kaios' !in node.values)
			|| (fields[1] == 'downstream' && !is_kaios && 'downstream' !in node.values) {
			continue
		}
		mut version := if date < first { '0' } else { '' }
		if version == '' {
			for item in fields[2..] {
				if item.all_before(':').i64() * day_ms > date {
					break
				}
				version = item.all_after(':')
			}
		}
		if version != '' {
			out << '${fields[0]} >= ${version}'
		}
	}
	return out
}
