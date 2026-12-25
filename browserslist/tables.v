module browserslist

import jsregexp

// The data of browserslist, read from the tables of data.v.

// Release is the date of a version, in seconds: none for a version not released.
struct Release {
	version string
	date    f64
	known   bool
}

// Browser is what a version of `data` has: `released` are the first of `versions`.
struct Browser {
	name     string
	versions []string
	released []string
	dates    []Release
}

// Usage is a table of percentages by version (`chrome 100`), in the order of its keys, without the
// ones without data.
struct Usage {
mut:
	names  []string
	values []f64
}

struct Electron {
	version string
	chrome  string
}

// Feature has a letter for each version of the browsers: `y` supported, `a` partially, `n` not, and `u`
// for a version without data.
struct Feature {
	browsers []string
	flags    map[string]string
}

// Database is the data of browserslist and what it has read of it.
@[heap]
pub struct Database {
mut:
	kinds       []QueryKind
	regexes     map[int]jsregexp.JsRegex
	agents      []string // the names, in their order
	browsers    map[string]Browser
	electron    []Electron
	nodes       []string
	global      Usage
	regions     map[string]Usage
	node_result string // `process.versions.node`, once asked
}

// open reads the tables every query needs.
pub fn open() &Database {
	mut db := &Database{
		kinds: query_kinds()
		nodes: node_versions.split(' ')
	}
	for item in electron_versions.split(' ') {
		db.electron << Electron{item.all_before(':'), item.all_after(':')}
	}
	for line in agents_table.split('\n') {
		fields := line.split('|')
		versions := fields[2].split(' ')
		db.agents << fields[0]
		db.browsers[fields[0]] = Browser{
			name:     fields[0]
			versions: versions
			released: versions[..fields[1].int()]
			dates:    fields[3].split(' ').map(Release{
				version: it.all_before(':')
				date:    it.all_after(':').f64()
				known:   it.all_after(':') != ''
			})
		}
		for item in fields[4].split(' ') {
			db.global.names << fields[0] + ' ' + item.all_before(':')
			db.global.values << if item.contains(':') {
				decimal(item.all_after(':'))
			} else {
				f64(0)
			}
		}
	}
	return db
}

// line_of is the rest of the line of a table that starts with a name.
fn line_of(table string, name string) ?string {
	start := if table.starts_with(name + ' ') {
		name.len + 1
	} else {
		(table.index('\n' + name + ' ')?) + name.len + 2
	}
	end := table.index_after('\n', start) or { table.len }
	return table[start..end]
}

// region ports loadCountry: the usage of a country or a continent.
fn (mut db Database) region(place string) !Usage {
	if place in db.regions {
		return db.regions[place]
	}
	line := line_of(regions_table, place) or { return error('Unknown region name `${place}`.') }
	unit := line.all_before(' ').f64()
	mut usage := Usage{}
	for index, part in line.all_after(' ').split('|') {
		browser := region_browsers.split(' ')[index]
		versions := db.browsers[browser].versions
		mut at := -1
		mut i := 0
		for i < part.len {
			// How many versions after the last one: a letter, or its index in parentheses.
			c := part[i]
			if c == `(` {
				close := part.index_after(')', i) or { part.len }
				at = part[i + 1..close].int()
				i = close + 1
			} else {
				at += if c >= `a` { int(c - `a`) + 1 } else { int(c - `A`) + 27 }
				i++
			}
			// The percentage: a number, or how many times the unit of the region it is.
			literal := i < part.len && part[i] == `=`
			if literal {
				i++
			}
			start := i
			for i < part.len && (is_digit(part[i]) || part[i] == `.`) {
				i++
			}
			value := decimal(part[start..i])
			usage.names << browser + ' ' + versions[at]
			usage.values << if literal { value } else { f64(i64(value * unit * 1e5 + 0.5)) / 1e5 }
		}
	}
	db.regions[place] = usage
	return usage
}

// feature ports loadFeature.
fn (db &Database) feature(name string) !Feature {
	mut browsers := feature_browsers.split(' ')
	line := line_of(features_table, name) or {
		browsers = feature_browsers_short.split(' ')
		line_of(features_table, '*' + name) or { return error('Unknown feature name `${name}`.') }
	}
	mut flags := map[string]string{}
	for index, runs in line.split(' ') {
		// Each letter with how many versions have it, the last one without.
		mut text := ''
		mut i := 0
		for i < runs.len {
			letter := runs[i].ascii_str()
			i++
			start := i
			for i < runs.len && is_digit(runs[i]) {
				i++
			}
			text += if start == i {
				letter.repeat(db.browsers[browsers[index]].versions.len - text.len)
			} else {
				letter.repeat(runs[start..i].int())
			}
		}
		flags[browsers[index]] = text
	}
	return Feature{
		browsers: browsers
		flags:    flags
	}
}
