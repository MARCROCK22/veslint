// Port of browserslist 4.30.0 with the data of its dependencies (data.v): the browsers that queries
// (`> 1%, not dead`) select, and the configuration files they come from.
module browserslist

import os
import time

// aliases are the other names of the browsers.
pub const aliases = {
	'fx':             'firefox'
	'ff':             'firefox'
	'ios':            'ios_saf'
	'explorer':       'ie'
	'blackberry':     'bb'
	'explorermobile': 'ie_mob'
	'operamini':      'op_mini'
	'operamobile':    'op_mob'
	'chromeandroid':  'and_chr'
	'firefoxandroid': 'and_ff'
	'ucandroid':      'and_uc'
	'qqandroid':      'and_qq'
}

// desktop_names are the browsers whose versions `mobile_to_desktop` takes from another.
const desktop_names = {
	'and_chr': 'chrome'
	'and_ff':  'firefox'
	'ie_mob':  'ie'
	'android': 'chrome'
}

const default_queries = ['> 0.5%', 'last 2 versions', 'Firefox ESR', 'not dead']

// Options are those of the function browserslist: `path` is where the configuration is looked for (the
// current directory when it is empty) and `env` the section of it to take.
pub struct Options {
pub:
	path              string
	env               string
	mobile_to_desktop bool
	now               i64 // the date in milliseconds, instead of the current one (BROWSERSLIST_NOW)
	depth             int
}

struct Context {
	Options
mut:
	has_now    bool
	now_ms     i64
	offset     i64 // the one of the local time
	custom     Usage
	has_custom bool
	level      int // how many configurations this one is in
}

// max_depth: queries that need themselves (`browserslist config` in the configuration) never end.
const max_depth = 100

// browserslist ports the function: the versions the queries select, by browser and from the newest.
// An error for a query it does not know.
pub fn (mut db Database) browserslist(queries []string, options Options) ![]string {
	if options.depth > max_depth {
		return error('Maximum call stack size exceeded')
	}
	path := if options.path == '' { os.getwd() } else { options.path }
	mut ctx := Context{
		Options: Options{
			...options
			path: path
		}
		now_ms:  options.now
		level:   options.depth
		has_now: options.now != 0
	}
	if !ctx.has_now {
		text := os.getenv('BROWSERSLIST_NOW')
		if text != '' {
			parsed := time.parse_iso8601(text) or {
				return error('BROWSERSLIST_NOW is not a valid date.')
			}
			ctx.now_ms = parsed.unix_milli()
			ctx.has_now = true
		} else {
			ctx.now_ms = time.now().unix_milli()
		}
	}
	ctx.offset = i64(time.offset()) * 1000
	ctx.custom, ctx.has_custom = db.usage_of_file(path)!
	return sort_result(db.resolve(queries, &ctx)!)
}

// resolve ports the function: the versions of each clause, joined.
fn (mut db Database) resolve(queries []string, ctx &Context) ![]string {
	mut set := map[string]bool{}
	for index, node in db.parse(queries)! {
		if node.not && index == 0 {
			return error('Write any browsers query (for instance, `defaults`) before `${node.query}`')
		}
		mut found := []string{}
		for item in db.select_query(node, ctx)! {
			parts := item.split(' ')
			if parts.len > 1 && parts[1] == '0' {
				browser := db.by_name(parts[0], ctx) or { return error('Unknown browser ${parts[0]}') }
				found << parts[0] + ' ' + browser.versions[0]
			} else {
				found << item
			}
		}
		if node.not {
			for item in found {
				set.delete(item)
			}
		} else if node.compose == 'or' {
			for item in found {
				set[item] = true
			}
		} else {
			mut filter := map[string]bool{}
			for item in found {
				filter[item] = true
			}
			mut next := map[string]bool{}
			for item, _ in set {
				if item in filter {
					next[item] = true
				}
			}
			set = next.move()
		}
	}
	return set.keys()
}

// by_name ports byName: the data of a browser, or that of its desktop one.
fn (db &Database) by_name(name string, ctx &Context) ?Browser {
	mut key := name.to_lower_ascii()
	key = aliases[key] or { key }
	if ctx.mobile_to_desktop && key in desktop_names {
		desktop := db.browsers[desktop_names[key]] or { return none }
		if key == 'android' {
			return normalize_android(db.browsers[key] or { return none }, desktop)
		}
		return Browser{
			...desktop
			name: key
		}
	}
	return db.browsers[key] or { return none }
}

const android_evergreen_first = '37'

// normalize_android ports normalizeAndroidData.
fn normalize_android(android Browser, chrome Browser) Browser {
	released := android_versions(android.released, chrome.released)
	mut dates := android.dates.clone()
	for version in released {
		if dates.any(it.version == version) {
			continue
		}
		for release in chrome.dates {
			if release.version == version {
				dates << release
			}
		}
	}
	order := js_key_order(dates.map(it.version))
	return Browser{
		name:     android.name
		versions: android_versions(android.versions, chrome.versions)
		released: released
		dates:    order.map(dates[it])
	}
}

fn android_versions(own []string, chrome []string) []string {
	mut out := own.filter(it in ['3', '4'] || (it.len > 1 && it[0] in [`2`, `3`, `4`] && it[1] == `.`))
	first := chrome.index(android_evergreen_first)
	out << chrome[if first < 0 { chrome.len - 1 } else { first }..]
	return out
}

// js_key_order is the order of Object.keys of an object with these keys, as their indexes: the ones
// that are integers go before, from the lowest.
fn js_key_order(keys []string) []int {
	mut integers := []int{}
	mut others := []int{}
	for index, key in keys {
		if key == '0' || (key.len > 0 && key.len < 10 && key[0] != `0` && key.bytes().all(is_digit(it))) {
			integers << index
		} else {
			others << index
		}
	}
	integers.sort_with_compare(fn [keys] (a &int, b &int) int {
		return keys[*a].int() - keys[*b].int()
	})
	integers << others
	return integers
}

// version_alias is browserslist.versionAliases[name][version]: the range a version is an end of.
fn (db &Database) version_alias(name string, version string) string {
	if name == 'firefox' && version == 'esr' {
		return firefox_esr
	}
	mut alias := ''
	for range_ in db.browsers[name].versions {
		if range_.contains('-') && version in range_.split('-') {
			alias = range_
		}
	}
	return alias
}

// normalize_version ports normalizeVersion, '' for none.
fn (db &Database) normalize_version(browser &Browser, version string) string {
	if version in browser.versions {
		return version
	}
	alias := db.version_alias(browser.name, version)
	if alias != '' {
		return alias
	}
	return if browser.versions.len == 1 { browser.versions[0] } else { '' }
}
