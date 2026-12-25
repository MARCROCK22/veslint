module rules

import math
import time

// Date.parse of V8 (src/date/dateparser-inl.h and dateparser.cc): the ISO 8601 texts of ECMAScript and,
// for any other text, its legacy parser. A `none` of js_date_scan is NaN.

const js_date_none = max_int // V8's kNone, a value that is not there

// js_date_keywords are the words the parser knows, by their first three letters in lower case.
const js_date_keywords = {
	'jan': JsDateWord{.month_name, 1}
	'feb': JsDateWord{.month_name, 2}
	'mar': JsDateWord{.month_name, 3}
	'apr': JsDateWord{.month_name, 4}
	'may': JsDateWord{.month_name, 5}
	'jun': JsDateWord{.month_name, 6}
	'jul': JsDateWord{.month_name, 7}
	'aug': JsDateWord{.month_name, 8}
	'sep': JsDateWord{.month_name, 9}
	'oct': JsDateWord{.month_name, 10}
	'nov': JsDateWord{.month_name, 11}
	'dec': JsDateWord{.month_name, 12}
	'am':  JsDateWord{.am_pm, 0}
	'pm':  JsDateWord{.am_pm, 12}
	'ut':  JsDateWord{.time_zone_name, 0}
	'utc': JsDateWord{.time_zone_name, 0}
	'z':   JsDateWord{.time_zone_name, 0}
	'gmt': JsDateWord{.time_zone_name, 0}
	'cdt': JsDateWord{.time_zone_name, -5}
	'cst': JsDateWord{.time_zone_name, -6}
	'edt': JsDateWord{.time_zone_name, -4}
	'est': JsDateWord{.time_zone_name, -5}
	'mdt': JsDateWord{.time_zone_name, -6}
	'mst': JsDateWord{.time_zone_name, -7}
	'pdt': JsDateWord{.time_zone_name, -7}
	'pst': JsDateWord{.time_zone_name, -8}
	't':   JsDateWord{.time_separator, 0}
}

enum JsDateKind {
	invalid // no date can have it (DateToken::Invalid)
	unknown
	white_space
	number
	symbol
	end
	word // a keyword that is not in the table
	month_name
	time_zone_name
	time_separator
	am_pm
}

struct JsDateWord {
	kind  JsDateKind
	value int
}

struct JsDateToken {
	kind   JsDateKind
	length int
	value  int
}

fn (t JsDateToken) is_symbol(symbol u8) bool {
	return t.kind == .symbol && t.value == int(symbol)
}

fn (t JsDateToken) is_sign() bool {
	return t.is_symbol(`+`) || t.is_symbol(`-`)
}

fn (t JsDateToken) is_number_of(length int) bool {
	return t.kind == .number && t.length == length
}

fn (t JsDateToken) is_z() bool {
	return t.kind == .time_zone_name && t.length == 1 && t.value == 0
}

// JsDateScanner is InputReader and DateStringTokenizer.
struct JsDateScanner {
	units []u16
mut:
	pos int
	// peek is the next token.
	peek JsDateToken
}

fn (s &JsDateScanner) unit() u16 {
	return if s.pos < s.units.len { s.units[s.pos] } else { 0 }
}

fn (s &JsDateScanner) at_digit() bool {
	return s.unit() >= `0` && s.unit() <= `9`
}

fn (s &JsDateScanner) at_letter() bool {
	// A line terminator is no white space there.
	return s.unit() >= `A` && (!is_js_space(rune(s.unit())) || s.unit() in [
		u16(0x2028),
		0x2029,
	])
}

fn (mut s JsDateScanner) next() JsDateToken {
	token := s.peek
	s.peek = s.scan()
	return token
}

fn (mut s JsDateScanner) skip(symbol u8) bool {
	if s.peek.is_symbol(symbol) {
		s.peek = s.scan()
		return true
	}
	return false
}

fn (mut s JsDateScanner) scan() JsDateToken {
	start := s.pos
	c := s.unit()
	if c == 0 {
		return JsDateToken{.end, 0, -1}
	}
	if s.at_digit() {
		// ReadUnsignedNumeral: the first nine digits after the zeros.
		for s.unit() == `0` {
			s.pos++
		}
		mut n := 0
		mut digits := 0
		for s.at_digit() {
			if digits < 9 {
				n = n * 10 + int(s.unit() - `0`)
			}
			digits++
			s.pos++
		}
		return JsDateToken{.number, s.pos - start, n}
	}
	if c == `:` || c == `-` || c == `+` || c == `.` || c == `)` {
		s.pos++
		return JsDateToken{.symbol, 1, int(c)}
	}
	if s.at_letter() {
		mut prefix := ''
		for s.at_letter() {
			if s.pos - start < 3 {
				unit := s.unit()
				prefix += if unit >= `A` && unit <= `Z` {
					u8(unit + 32).ascii_str()
				} else if unit < 0x80 {
					u8(unit).ascii_str()
				} else {
					'?'
				}
			}
			s.pos++
		}
		length := s.pos - start
		// Only the names of months may have more letters.
		if word := js_date_keywords[prefix] {
			if length <= 3 || word.kind == .month_name {
				return JsDateToken{word.kind, length, word.value}
			}
		}
		return JsDateToken{.word, length, 0}
	}
	if is_js_space(rune(c)) {
		s.pos++
		return JsDateToken{.white_space, 1, -1}
	}
	if c == `(` {
		mut balance := 0
		for {
			if s.unit() == `)` {
				balance--
			} else if s.unit() == `(` {
				balance++
			}
			s.pos++
			if balance <= 0 || s.unit() == 0 {
				break
			}
		}
		return JsDateToken{.unknown, 1, -1}
	}
	s.pos++
	return JsDateToken{.unknown, 1, -1}
}

// JsDateDay, JsDateTime and JsDateZone are DayComposer, TimeComposer and TimeZoneComposer.
struct JsDateDay {
mut:
	parts       []int
	named_month int = js_date_none
	iso         bool
}

fn (mut d JsDateDay) add(n int) bool {
	if d.parts.len >= 3 {
		return false
	}
	d.parts << n
	return true
}

// date is the year, the month (from 1) and the day.
fn (d &JsDateDay) date() ?(int, int, int) {
	if d.parts.len < 1 {
		return none
	}
	mut parts := d.parts.clone()
	for parts.len < 3 {
		parts << 1
	}
	mut year := 0
	mut month := 0
	mut day := 0
	if d.named_month == js_date_none {
		if d.iso || !js_date_between(parts[0], 1, 31) {
			year, month, day = parts[0], parts[1], parts[2]
		} else {
			// Write has filled the parts, so there are always three.
			month, day, year = parts[0], parts[1], parts[2]
		}
	} else {
		month = d.named_month
		if !js_date_between(parts[0], 1, 31) {
			year, day = parts[0], parts[1]
		} else {
			day, year = parts[0], parts[1]
		}
	}
	if !d.iso {
		if js_date_between(year, 0, 49) {
			year += 2000
		} else if js_date_between(year, 50, 99) {
			year += 1900
		}
	}
	if !js_date_between(month, 1, 12) || !js_date_between(day, 1, 31) {
		return none
	}
	return year, month, day
}

struct JsDateTime {
mut:
	parts       []int
	hour_offset int = js_date_none
}

fn (t &JsDateTime) expects(n int) bool {
	return match t.parts.len {
		1, 2 { js_date_between(n, 0, 59) }
		3 { js_date_between(n, 0, 999) }
		else { false }
	}
}

fn (mut t JsDateTime) add(n int) bool {
	if t.parts.len >= 4 {
		return false
	}
	t.parts << n
	return true
}

fn (mut t JsDateTime) add_final(n int) {
	t.add(n)
	for t.parts.len < 4 {
		t.parts << 0
	}
}

// milliseconds is the time of the day.
fn (t &JsDateTime) milliseconds() ?i64 {
	mut parts := t.parts.clone()
	for parts.len < 4 {
		parts << 0
	}
	mut hour := parts[0]
	if t.hour_offset != js_date_none {
		if !js_date_between(hour, 0, 12) {
			return none
		}
		hour = hour % 12 + t.hour_offset
	}
	if !js_date_between(hour, 0, 23) || !js_date_between(parts[1], 0, 59)
		|| !js_date_between(parts[2], 0, 59) || !js_date_between(parts[3], 0, 999) {
		// A 24th hour is allowed if the rest is 0.
		if hour != 24 || parts[1] != 0 || parts[2] != 0 || parts[3] != 0 {
			return none
		}
	}
	return i64(hour) * 3600000 + i64(parts[1]) * 60000 + i64(parts[2]) * 1000 + parts[3]
}

struct JsDateZone {
mut:
	sign   int = js_date_none
	hour   int = js_date_none
	minute int = js_date_none
}

fn (mut z JsDateZone) set(hours int) {
	z.sign = if hours < 0 { -1 } else { 1 }
	z.hour = hours * z.sign
	z.minute = 0
}

fn js_date_between(x int, low int, high int) bool {
	return x >= low && x <= high
}

// js_date_milliseconds ports ReadMilliseconds: the first three digits of the number.
fn js_date_milliseconds(token JsDateToken) int {
	mut number := token.value
	mut length := token.length
	if length == 1 {
		return number * 100
	}
	if length == 2 {
		return number * 10
	}
	if length > 9 {
		length = 9
	}
	for length > 3 {
		number /= 10
		length--
	}
	return number
}

// js_date_scan is DateParser::Parse: the milliseconds since 1970 as if the text were of UTC, and the
// seconds of its time zone from UTC when it has one (js_date_none: local time).
fn js_date_scan(text string) ?(f64, int) {
	mut s := JsDateScanner{
		units: utf16_units(text)
	}
	s.peek = s.scan()
	mut day := JsDateDay{}
	mut clock := JsDateTime{}
	mut zone := JsDateZone{}
	mut token := js_date_iso(mut s, mut day, mut clock, mut zone)
	if token.kind == .invalid {
		return none
	}
	mut has_read_number := day.parts.len > 0
	for token.kind != .end {
		if token.kind == .number {
			has_read_number = true
			n := token.value
			if s.skip(`:`) {
				if s.skip(`:`) {
					if clock.parts.len > 0 {
						return none
					}
					clock.add(n)
					clock.add(0)
				} else {
					if !clock.add(n) {
						return none
					}
					if s.peek.is_symbol(`.`) {
						s.next()
					}
				}
			} else if s.skip(`.`) && clock.expects(n) {
				clock.add(n)
				if s.peek.kind != .number {
					return none
				}
				clock.add_final(js_date_milliseconds(s.next()))
			} else if zone.hour != js_date_none && zone.minute == js_date_none
				&& js_date_between(n, 0, 59) {
				zone.minute = n
			} else if clock.expects(n) {
				clock.add_final(n)
				// The end, white space, `Z`, `+` or `-` has to follow the time.
				if s.peek.kind !in [.end, .white_space] && !s.peek.is_z() && !s.peek.is_sign() {
					return none
				}
			} else {
				if !day.add(n) {
					return none
				}
				s.skip(`-`)
			}
		} else if token.kind in [.word, .month_name, .time_zone_name, .time_separator, .am_pm] {
			if token.kind == .am_pm && clock.parts.len > 0 {
				clock.hour_offset = token.value
			} else if token.kind == .month_name {
				day.named_month = token.value
				s.skip(`-`)
			} else if token.kind == .time_zone_name && has_read_number {
				zone.set(token.value)
			} else {
				// Other words are only allowed before the first number, and apart from it.
				if has_read_number || s.peek.kind == .number {
					return none
				}
			}
		} else if token.is_sign() && ((zone.hour == 0 && zone.minute == 0) || clock.parts.len > 0) {
			// An offset, only after UTC or a time.
			zone.sign = if token.is_symbol(`-`) { -1 } else { 1 }
			mut n := 0
			mut length := 0
			if s.peek.kind == .number {
				number := s.next()
				length = number.length
				n = number.value
			}
			has_read_number = true
			if s.peek.is_symbol(`:`) {
				zone.hour = n
				zone.minute = js_date_none
			} else if length in [1, 2] {
				zone.hour = n
				zone.minute = 0
			} else if length in [3, 4] {
				zone.hour = n / 100
				zone.minute = n % 100
			} else {
				return none
			}
		} else if (token.is_sign() || token.is_symbol(`)`)) && has_read_number {
			return none
		}
		token = s.next()
	}
	year, month, date := day.date()?
	milliseconds := clock.milliseconds()?
	mut offset := js_date_none
	if zone.sign != js_date_none {
		hour := if zone.hour == js_date_none { 0 } else { zone.hour }
		minute := if zone.minute == js_date_none { 0 } else { zone.minute }
		// In unsigned integers of 32 bits, up to the largest small integer.
		seconds := u32(hour) * 3600 + u32(minute) * 60
		if seconds > u32(max_int) {
			return none
		}
		offset = int(seconds) * zone.sign
	}
	return f64(pf_days_from_civil(year, month, 1) + date - 1) * 86400000 + f64(milliseconds), offset
}

// js_date_iso ports ParseES5DateTime: `yyyy-MM-ddTHH:mm:ss.sssZ` and its shorter forms. It gives the token
// the legacy parser goes on with: the end when the whole text is one of them.
fn js_date_iso(mut s JsDateScanner, mut day JsDateDay, mut clock JsDateTime, mut zone JsDateZone) JsDateToken {
	invalid := JsDateToken{.invalid, 0, -1}
	if s.peek.is_sign() {
		sign := s.next()
		if !s.peek.is_number_of(6) {
			return sign
		}
		year := s.next().value
		if sign.is_symbol(`-`) && year == 0 {
			return sign
		}
		day.add(if sign.is_symbol(`-`) { -year } else { year })
	} else if s.peek.is_number_of(4) {
		day.add(s.next().value)
	} else {
		return s.next()
	}
	if s.skip(`-`) {
		if !s.peek.is_number_of(2) || !js_date_between(s.peek.value, 1, 12) {
			return s.next()
		}
		day.add(s.next().value)
		if s.skip(`-`) {
			if !s.peek.is_number_of(2) || !js_date_between(s.peek.value, 1, 31) {
				return s.next()
			}
			day.add(s.next().value)
		}
	}
	if s.peek.kind != .time_separator {
		if s.peek.kind != .end {
			return s.next()
		}
	} else {
		s.next()
		if !s.peek.is_number_of(2) || !js_date_between(s.peek.value, 0, 24) {
			return invalid
		}
		// 24:00:00.000 is the only time with that hour.
		hour_is_24 := s.peek.value == 24
		clock.add(s.next().value)
		if !s.skip(`:`) {
			return invalid
		}
		if !s.peek.is_number_of(2) || !js_date_between(s.peek.value, 0, 59)
			|| (hour_is_24 && s.peek.value > 0) {
			return invalid
		}
		clock.add(s.next().value)
		if s.skip(`:`) {
			if !s.peek.is_number_of(2) || !js_date_between(s.peek.value, 0, 59)
				|| (hour_is_24 && s.peek.value > 0) {
				return invalid
			}
			clock.add(s.next().value)
			if s.skip(`.`) {
				if s.peek.kind != .number || (hour_is_24 && s.peek.value > 0) {
					return invalid
				}
				clock.add(js_date_milliseconds(s.next()))
			}
		}
		if s.peek.is_z() {
			s.next()
			zone.set(0)
		} else if s.peek.is_sign() {
			zone.sign = if s.next().is_symbol(`+`) { 1 } else { -1 }
			if s.peek.is_number_of(4) {
				number := s.next().value
				if !js_date_between(number / 100, 0, 23) || !js_date_between(number % 100, 0, 59) {
					return invalid
				}
				zone.hour = number / 100
				zone.minute = number % 100
			} else {
				if !s.peek.is_number_of(2) || !js_date_between(s.peek.value, 0, 23) {
					return invalid
				}
				zone.hour = s.next().value
				if !s.skip(`:`) || !s.peek.is_number_of(2) || !js_date_between(s.peek.value, 0, 59) {
					return invalid
				}
				zone.minute = s.next().value
			}
		}
		if s.peek.kind != .end {
			return invalid
		}
	}
	if zone.hour == js_date_none && clock.parts.len == 0 {
		zone.set(0)
	}
	day.iso = true
	return JsDateToken{.end, 0, -1}
}

// js_date_parse is Date.parse(text): the milliseconds since 1970, or none for NaN.
fn js_date_parse(text string) ?f64 {
	local, offset := js_date_scan(text)?
	// ParseDateTimeString: DateCache::kMaxTimeBeforeUTCInMs, a month more, bounds the local times.
	if offset != js_date_none {
		return js_time_clip(local - f64(offset) * 1000)
	}
	if math.abs(local) > js_max_time + 2592000000.0 {
		return none
	}
	return js_time_clip(js_local_to_utc(local))
}

const js_max_time = 8.64e15

// js_time_clip ports TimeClip: the milliseconds a Date may have.
fn js_time_clip(ms f64) ?f64 {
	if math.is_nan(ms) || math.abs(ms) > js_max_time {
		return none
	}
	return math.trunc(ms) + 0.0
}

// js_local_to_utc is the instant of a local time. As in V8, a time that a change of the clocks skips
// or repeats has the offset from before the change.
fn js_local_to_utc(local f64) f64 {
	seconds := i64(math.floor(local / 1000))
	before := js_local_offset(seconds - 86400)
	if js_local_offset(seconds - before) == before {
		return local - f64(before) * 1000
	}
	after := js_local_offset(seconds + 86400)
	if js_local_offset(seconds - after) == after {
		return local - f64(after) * 1000
	}
	return local - f64(before) * 1000
}

// js_local_offset is the seconds of the local time from UTC at that instant.
fn js_local_offset(seconds i64) i64 {
	at := time.unix(seconds)
	return at.local().unix() - at.unix()
}

// js_date_iso_text ports Date.prototype.toISOString.
fn js_date_iso_text(ms f64) string {
	total := i64(ms)
	mut days := total / 86400000
	mut rest := total % 86400000
	if rest < 0 {
		rest += 86400000
		days--
	}
	year, month, day := js_civil_from_days(days)
	year_text := if year < 0 {
		'-${-year:06d}'
	} else if year > 9999 {
		'+${year:06d}'
	} else {
		'${year:04d}'
	}
	return '${year_text}-${month:02d}-${day:02d}T${rest / 3600000:02d}:${rest / 60000 % 60:02d}:${rest / 1000 % 60:02d}.${rest % 1000:03d}Z'
}

// js_civil_from_days is the date of the days from 1970-01-01, the inverse of pf_days_from_civil.
fn js_civil_from_days(days i64) (i64, i64, i64) {
	z := days + 719468
	era := (if z >= 0 { z } else { z - 146096 }) / 146097
	doe := z - era * 146097
	yoe := (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365
	doy := doe - (365 * yoe + yoe / 4 - yoe / 100)
	mp := (5 * doy + 2) / 153
	month := if mp < 10 { mp + 3 } else { mp - 9 }
	return yoe + era * 400 + i64(month <= 2), month, doy - (153 * mp + 2) / 5 + 1
}
