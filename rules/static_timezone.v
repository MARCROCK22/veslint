module rules

import math
import strconv
import sync
import time

// The local time of static_date.v, as Node finds it: the time zone is the one ICU detects
// (static_timezone_nix.c.v and static_timezone_windows.c.v), and its offsets and names are the ones
// of the ICU of Node (static_time_zones.v), not the ones of the C library.

// js_zone_start is the time (in seconds) the changes of a zone are counted from.
const js_zone_start = i64(-10000000000)

struct JsZoneOffset {
	seconds  i64
	daylight bool
}

// JsZoneRule is a change of offset of every year: at a local time (in seconds) of the first weekday
// from a day of a month.
struct JsZoneRule {
	month   int
	first   int
	weekday int
	seconds i64
	offset  int // the one after it
}

@[heap]
struct JsZone {
mut:
	standard string
	daylight string
	offsets  []JsZoneOffset
	// The times (in seconds) the offset changes at, and the offset from each one on; the first one is
	// before any date.
	times []i64
	kinds []int
	// The changes of every year from `rule_year`, or none.
	rules     []JsZoneRule
	rule_year int
}

const js_zone_data = &JsZone{}
const js_zone_once = sync.new_once()

// js_zone is the time zone of this process. It is only looked for when a constant needs it.
fn js_zone() &JsZone {
	mut once := js_zone_once
	once.do(js_load_zone)
	return js_zone_data
}

fn js_load_zone() {
	unsafe {
		mut zone := js_zone_data
		*zone = js_detect_zone()
	}
}

// js_named_zone is the zone ICU has with a name.
fn js_named_zone(name string) ?JsZone {
	mut id := name
	if name.len == 3 {
		for line in js_zone_links.split('\n') {
			if line.starts_with(name) {
				id = line[4..]
			}
		}
	}
	for line in js_time_zones.split('\n') {
		if line.contains(id) && id in line.all_before('|').split(' ') {
			return js_read_zone(line)
		}
	}
	return none
}

// js_fixed_zone is a zone with one offset. A name ICU does not know has none in the texts.
fn js_fixed_zone(name string, seconds i64) JsZone {
	standard := if zone := js_named_zone(name) { zone.standard } else { js_offset_name(seconds) }
	return JsZone{
		standard: standard
		daylight: standard
		offsets:  [JsZoneOffset{seconds, false}]
		times:    [i64(min_i64)]
		kinds:    [0]
	}
}

fn js_offset_name(seconds i64) string {
	n := int(math.abs(seconds))
	mut text := 'GMT${if seconds < 0 { '-' } else { '+' }}${js_pad(n / 3600, 2)}:${js_pad(n / 60 % 60, 2)}'
	if n % 60 > 0 {
		text += ':${js_pad(n % 60, 2)}'
	}
	return text
}

// js_read_zone reads a line of js_time_zones.
fn js_read_zone(line string) JsZone {
	fields := line.split('|')
	mut zone := JsZone{
		standard: fields[1]
		daylight: if fields[2] == '' { fields[1] } else { fields[2] }
	}
	for text in fields[3].split(' ') {
		zone.offsets << JsZoneOffset{text.trim_right('*').i64(), text.ends_with('*')}
	}
	changes := fields[4]
	zone.times << i64(min_i64)
	zone.kinds << int(changes[0] - `A`)
	mut at := js_zone_start
	mut i := 1
	for i < changes.len {
		in_seconds := changes[i] == `.`
		if in_seconds {
			i++
		}
		start := i
		for changes[i] < `A` || changes[i] > `Z` {
			i++
		}
		n := strconv.parse_int(changes[start..i], 36, 64) or { 0 }
		at += if in_seconds { n } else { n * 3600 }
		zone.times << at
		zone.kinds << int(changes[i] - `A`)
		i++
	}
	if fields[5] != '' {
		parts := fields[5].split(' ')
		zone.rule_year = parts[0].int()
		for part in parts[1..] {
			numbers := part.split('.')
			zone.rules << JsZoneRule{
				month:   numbers[0].int()
				first:   numbers[1].int()
				weekday: numbers[2].int()
				seconds: numbers[3].i64()
				offset:  int(numbers[4][0] - `A`)
			}
		}
	}
	return zone
}

// change_of_year is the time a rule changes the offset at in a year.
fn (z &JsZone) change_of_year(rule int, year i64) i64 {
	r := z.rules[rule]
	before := z.offsets[z.rules[1 - rule].offset]
	mut day := js_days_of_month(year, r.month) + r.first - 1
	weekday := ((day + 4) % 7 + 7) % 7
	day += (r.weekday - weekday + 7) % 7
	return day * 86400 + r.seconds - before.seconds
}

// offset_at is the offset at a time in milliseconds, which is a local time or not. A local time that
// is skipped or repeated has the offset before the change.
fn (z &JsZone) offset_at(t i64, local bool) JsZoneOffset {
	mut seconds := t / 1000
	if seconds * 1000 > t {
		seconds--
	}
	if z.rules.len == 2 {
		year := i64(js_date_fields(t).year)
		if year >= z.rule_year {
			mut best := i64(min_i64)
			mut offset := -1
			for y in [year - 1, year, year + 1] {
				if y < z.rule_year {
					continue
				}
				for i in 0 .. 2 {
					mut at := z.change_of_year(i, y)
					if local {
						at += math.max(z.offsets[z.rules[i].offset].seconds, z.offsets[z.rules[1 - i].offset].seconds)
					}
					if at <= seconds && at > best {
						best = at
						offset = z.rules[i].offset
					}
				}
			}
			if offset >= 0 {
				return z.offsets[offset]
			}
		}
	}
	mut low := 0
	mut high := z.times.len
	for low + 1 < high {
		mid := (low + high) / 2
		mut at := z.times[mid]
		if local {
			at += math.max(z.offsets[z.kinds[mid]].seconds, z.offsets[z.kinds[mid - 1]].seconds)
		}
		if at <= seconds {
			low = mid
		} else {
			high = mid
		}
	}
	return z.offsets[z.kinds[low]]
}

fn (z &JsZone) offset_ms(t i64, local bool) i64 {
	return z.offset_at(t, local).seconds * 1000
}

// name_at is the name in the text of a date (DateCache::LocalTimezone): outside the times of 32 bits
// V8 asks for a year of 2008 to 2035 that starts on the same weekday.
fn (z &JsZone) name_at(t i64) string {
	mut at := t
	if t < 0 || t > i64(max_i32) * 1000 {
		fields := js_date_fields(t)
		year := i64(fields.year)
		leap := year % 4 == 0 && (year % 100 != 0 || year % 400 == 0)
		weekday := ((js_days_of_month(year, 0) + 4) % 7 + 7) % 7
		recent := (if leap { 1956 } else { 1967 }) + (weekday * 12) % 28
		same := 2008 + (recent + 84 - 2008) % 28
		at = (js_days_of_month(same, fields.month) + fields.date - 1) * js_ms_per_day + fields.ms
	}
	return if z.offset_at(at, false).daylight { z.daylight } else { z.standard }
}

// standard_now is the offset of the zone now without its daylight saving time.
fn (z &JsZone) standard_now() i64 {
	now := time.utc().unix_milli()
	for months in 0 .. 12 {
		offset := z.offset_at(now - i64(months) * 30 * js_ms_per_day, false)
		if !offset.daylight {
			return offset.seconds
		}
	}
	return z.offset_at(now, false).seconds
}
