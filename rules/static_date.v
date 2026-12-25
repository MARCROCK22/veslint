module rules

import math
import time

// Date for static_value.v, as V8 computes it (src/date/date.cc, dateparser.cc and builtins-date.cc):
// the time values, the parser of dates (the ISO format, and the old one for any other text) and the
// texts. The local time is the one of the machine (static_timezone.v), and `Date()` and
// `new Date()` give the time of the evaluation.

const js_ms_per_day = i64(86400000)
const js_max_time = 8.64e15
// js_max_local_time is kMaxTimeBeforeUTCInMs: the largest local time that is converted to UTC.
const js_max_local_time = 8.64e15 + 2592000000.0

const js_month_days = [0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334]!
const js_week_names = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat']
const js_month_names = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov',
	'Dec']

fn js_date_now() f64 {
	return f64(time.utc().unix_milli())
}

fn js_is_finite(x f64) bool {
	return !math.is_nan(x) && !math.is_inf(x, 0)
}

// js_days_of_month is the day (from 1970-01-01) a month starts at; the month is from 0 to 11.
fn js_days_of_month(year i64, month int) i64 {
	y := year + 399999
	base := i64(365) * 401969 + 401969 / 4 - 401969 / 100 + 401969 / 400
	mut day := 365 * y + y / 4 - y / 100 + y / 400 - base + js_month_days[month]
	if month > 1 && year % 4 == 0 && (year % 100 != 0 || year % 400 == 0) {
		day++
	}
	return day
}

// js_make_day ports MakeDay.
fn js_make_day(year f64, month f64, date f64) f64 {
	if !(math.abs(year) <= 1000000) || !(math.abs(month) <= 10000000) || !js_is_finite(date) {
		return math.nan()
	}
	mut y := i64(year)
	mut m := i64(month)
	y += m / 12
	m %= 12
	if m < 0 {
		m += 12
		y--
	}
	return f64(js_days_of_month(y, int(m)) - 1) + math.trunc(date)
}

// js_make_time ports MakeTime, js_make_date MakeDate.
fn js_make_time(hour f64, minute f64, second f64, ms f64) f64 {
	if !js_is_finite(hour) || !js_is_finite(minute) || !js_is_finite(second) || !js_is_finite(ms) {
		return math.nan()
	}
	return math.trunc(hour) * 3600000 + math.trunc(minute) * 60000 + math.trunc(second) * 1000 +
		math.trunc(ms)
}

fn js_make_date(day f64, ms f64) f64 {
	return if js_is_finite(day) && js_is_finite(ms) { ms + day * 86400000 } else { math.nan() }
}

fn js_time_clip(t f64) f64 {
	return if math.abs(t) <= js_max_time { math.trunc(t) + 0 } else { math.nan() }
}

// js_local_to_utc is the time value of a local time.
fn js_local_to_utc(t f64) f64 {
	if !(math.abs(t) <= js_max_local_time) {
		return math.nan()
	}
	local := i64(t)
	return js_time_clip(f64(local - js_zone().offset_ms(local, true)))
}

// JsDateFields are the fields of a time.
struct JsDateFields {
mut:
	day     i64 // from 1970-01-01
	year    int
	month   int
	date    int
	weekday int
	ms      int // in the day
}

fn js_date_fields(t i64) JsDateFields {
	mut day := t / js_ms_per_day
	if day * js_ms_per_day > t {
		day--
	}
	mut fields := JsDateFields{
		day:     day
		weekday: int(((day + 4) % 7 + 7) % 7)
		ms:      int(t - day * js_ms_per_day)
	}
	mut year := i64(math.floor(f64(day) / 365.2425)) + 1970
	for js_days_of_month(year, 0) > day {
		year--
	}
	for js_days_of_month(year + 1, 0) <= day {
		year++
	}
	mut month := 11
	for js_days_of_month(year, month) > day {
		month--
	}
	fields.year = int(year)
	fields.month = month
	fields.date = int(day - js_days_of_month(year, month)) + 1
	return fields
}

fn js_pad(n int, size int) string {
	text := math.abs(n).str()
	padded := if text.len < size { '0'.repeat(size - text.len) + text } else { text }
	return if n < 0 { '-' + padded } else { padded }
}

// js_date_text ports ToDateString: `date` and `time` of a local time (`Thu Jan 01 1970` and
// `00:00:00 GMT+0000 (Coordinated Universal Time)`).
fn js_date_text(t f64, with_date bool, with_time bool) string {
	if math.is_nan(t) {
		return 'Invalid Date'
	}
	utc := i64(t)
	zone := js_zone()
	offset := zone.offset_ms(utc, false)
	fields := js_date_fields(utc + offset)
	mut parts := []string{}
	if with_date {
		parts << '${js_week_names[fields.weekday]} ${js_month_names[fields.month]} ${js_pad(fields.date, 2)} ${js_pad(fields.year, 4)}'
	}
	if with_time {
		minutes := int(math.abs(offset) / 60000)
		sign := if offset <= -60000 { '-' } else { '+' }
		parts << '${js_clock(fields.ms)} GMT${sign}${js_pad(minutes / 60, 2)}${js_pad(minutes % 60, 2)} (${zone.name_at(utc)})'
	}
	return parts.join(' ')
}

fn js_clock(ms int) string {
	return '${js_pad(ms / 3600000, 2)}:${js_pad(ms / 60000 % 60, 2)}:${js_pad(ms / 1000 % 60, 2)}'
}

fn js_date_string(t f64) string {
	return js_date_text(t, true, true)
}

fn js_iso_string(t f64) string {
	fields := js_date_fields(i64(t))
	year := if fields.year >= 0 && fields.year <= 9999 {
		js_pad(fields.year, 4)
	} else {
		(if fields.year < 0 { '-' } else { '+' }) + js_pad(math.abs(fields.year), 6)
	}
	return '${year}-${js_pad(fields.month + 1, 2)}-${js_pad(fields.date, 2)}T${js_clock(fields.ms)}.${js_pad(fields.ms % 1000, 3)}Z'
}

// date_construct is the time value of `new Date(…)`.
fn (mut r JsRealm) date_construct(args []JsAny) ?f64 {
	if args.len == 0 {
		return js_date_now()
	}
	if args.len == 1 {
		if args[0].kind == .date_ {
			return js_loaded(args[0]).data.primitive.number
		}
		p := r.to_primitive(args[0], 'default')?
		return if p.kind == .string_ {
			js_parse_date(js_units(p))
		} else {
			js_time_clip(r.to_number(p)?)
		}
	}
	return js_local_to_utc(r.date_of_fields(args)?)
}

// date_of_fields is the time that a year, a month and the others after it are.
fn (mut r JsRealm) date_of_fields(args []JsAny) ?f64 {
	mut fields := [math.nan(), 0, 1, 0, 0, 0, 0]
	for i in 0 .. math.min(args.len, 7) {
		fields[i] = r.to_number(args[i])?
	}
	year := math.trunc(fields[0])
	if year >= 0 && year <= 99 {
		fields[0] = 1900 + year
	}
	return js_make_date(js_make_day(fields[0], fields[1], fields[2]), js_make_time(fields[3], fields[4],
		fields[5], fields[6]))
}

fn (mut r JsRealm) date_function(name string, args []JsAny) ?JsAny {
	return match name {
		'now' { js_any_number(js_date_now()) }
		'parse' { js_any_number(js_parse_date(r.to_units(js_arg(args, 0))?)) }
		'UTC' { js_any_number(js_time_clip(r.date_of_fields(args)?)) }
		else { none }
	}
}

fn (mut r JsRealm) date_method(name string, this JsAny, args []JsAny) ?JsAny {
	a := js_arg(args, 0)
	if name == '[Symbol.toPrimitive]' {
		if !stv_is_object(this) || a.kind != .string_ {
			return none
		}
		hint := js_string_text(a)
		if hint !in ['default', 'string', 'number'] {
			return none
		}
		return r.ordinary_to_primitive(this, if hint == 'number' { hint } else { 'string' })
	}
	if name == 'toJSON' {
		o := js_to_object(this)?
		p := r.to_primitive(o, 'number')?
		if p.kind == .number_ && !js_is_finite(p.number) {
			return js_any_null()
		}
		return r.invoke(o, 'toISOString', [])
	}
	if this.kind != .date_ {
		return none
	}
	t := js_loaded(this).data.primitive.number
	match name {
		'getTime', 'valueOf' {
			return js_any_number(t)
		}
		'toString' {
			return js_any_text(js_date_string(t))
		}
		'toDateString' {
			return js_any_text(js_date_text(t, true, false))
		}
		'toTimeString' {
			return js_any_text(js_date_text(t, false, true))
		}
		'toISOString' {
			return if math.is_nan(t) { none } else { js_any_text(js_iso_string(t)) }
		}
		'toUTCString' {
			if math.is_nan(t) {
				return js_any_text('Invalid Date')
			}
			fields := js_date_fields(i64(t))
			return js_any_text('${js_week_names[fields.weekday]}, ${js_pad(fields.date, 2)} ${js_month_names[fields.month]} ${js_pad(fields.year, 4)} ${js_clock(fields.ms)} GMT')
		}
		'toLocaleString', 'toLocaleDateString', 'toLocaleTimeString' {
			return r.locale_text(args)
		}
		'toTemporalInstant' {
			return if math.is_nan(t) { none } else { js_new_opaque('Object.prototype') }
		}
		else {}
	}
	if name.starts_with('set') {
		return r.date_setter(name[3..], this, args)
	}
	if math.is_nan(t) {
		return js_any_number(t)
	}
	utc := i64(t)
	if name == 'getTimezoneOffset' {
		return js_any_number(f64(-js_zone().offset_ms(utc, false) / 60000) + 0)
	}
	is_utc := name.starts_with('getUTC')
	fields := js_date_fields(if is_utc { utc } else { utc + js_zone().offset_ms(utc, false) })
	return js_any_number(match name[if is_utc { 6 } else { 3 }..] {
		'Date' { fields.date }
		'Day' { fields.weekday }
		'FullYear' { fields.year }
		'Hours' { fields.ms / 3600000 }
		'Milliseconds' { fields.ms % 1000 }
		'Minutes' { fields.ms / 60000 % 60 }
		'Month' { fields.month }
		'Seconds' { fields.ms / 1000 % 60 }
		'Year' { fields.year - 1900 }
		else { return none }
	})
}

// date_setter is setDate and the others.
fn (mut r JsRealm) date_setter(name string, this JsAny, args []JsAny) ?JsAny {
	mut numbers := []f64{}
	for i in 0 .. math.min(math.max(args.len, 1), 4) {
		numbers << r.to_number(js_arg(args, i))?
	}
	mut o := js_loaded(this)
	t := o.data.primitive.number
	if name == 'Time' {
		o.data.primitive = js_any_number(js_time_clip(numbers[0]))
		return o.data.primitive
	}
	is_utc := name.starts_with('UTC')
	field := if is_utc { name[3..] } else { name }
	is_year := field in ['FullYear', 'Year']
	if math.is_nan(t) && !is_year {
		return js_any_number(t)
	}
	utc := if math.is_nan(t) { i64(0) } else { i64(t) }
	fields := js_date_fields(if is_utc || math.is_nan(t) {
		utc
	} else {
		utc + js_zone().offset_ms(utc, false)
	})
	mut day := [f64(fields.year), fields.month, fields.date]
	mut clock := [f64(fields.ms / 3600000), fields.ms / 60000 % 60, fields.ms / 1000 % 60,
		fields.ms % 1000]
	mut first, count := match field {
		'FullYear' { 0, 3 }
		'Year' { 0, 1 }
		'Month' { 1, 2 }
		'Date' { 2, 1 }
		'Hours' { 0, 4 }
		'Minutes' { 1, 3 }
		'Seconds' { 2, 2 }
		else { 3, 1 }
	}
	if field == 'Year' {
		if math.is_nan(numbers[0]) {
			o.data.primitive = js_any_number(math.nan())
			return o.data.primitive
		}
		year := math.trunc(numbers[0])
		if year >= 0 && year <= 99 {
			numbers[0] = year + 1900
		}
	}
	is_day := field in ['FullYear', 'Year', 'Month', 'Date']
	for n in 0 .. math.min(count, numbers.len) {
		if is_day {
			day[first] = numbers[n]
		} else {
			clock[first] = numbers[n]
		}
		first++
	}
	date := js_make_date(if is_day {
		js_make_day(day[0], day[1], day[2])
	} else {
		f64(fields.day)
	}, if is_day { f64(fields.ms) } else { js_make_time(clock[0], clock[1], clock[2], clock[3]) })
	o.data.primitive = js_any_number(if is_utc { js_time_clip(date) } else { js_local_to_utc(date) })
	return o.data.primitive
}

// The parser of dates.

enum JsDateTokenKind as u8 {
	invalid
	unknown
	space
	number
	symbol
	end
	month
	zone
	separator // the `T` between the date and the time
	am_pm
	word
}

struct JsDateToken {
	kind   JsDateTokenKind
	value  int
	length int
}

fn (t JsDateToken) is_symbol(c u8) bool {
	return t.kind == .symbol && t.value == int(c)
}

fn (t JsDateToken) is_sign() bool {
	return t.is_symbol(`+`) || t.is_symbol(`-`)
}

fn (t JsDateToken) is_number(length int) bool {
	return t.kind == .number && t.length == length
}

// js_date_words are the words the parser knows, by their first three letters.
const js_date_words = {
	'jan': JsDateToken{.month, 1, 0}
	'feb': JsDateToken{.month, 2, 0}
	'mar': JsDateToken{.month, 3, 0}
	'apr': JsDateToken{.month, 4, 0}
	'may': JsDateToken{.month, 5, 0}
	'jun': JsDateToken{.month, 6, 0}
	'jul': JsDateToken{.month, 7, 0}
	'aug': JsDateToken{.month, 8, 0}
	'sep': JsDateToken{.month, 9, 0}
	'oct': JsDateToken{.month, 10, 0}
	'nov': JsDateToken{.month, 11, 0}
	'dec': JsDateToken{.month, 12, 0}
	'am':  JsDateToken{.am_pm, 0, 0}
	'pm':  JsDateToken{.am_pm, 12, 0}
	'ut':  JsDateToken{.zone, 0, 0}
	'utc': JsDateToken{.zone, 0, 0}
	'z':   JsDateToken{.zone, 0, 0}
	'gmt': JsDateToken{.zone, 0, 0}
	'cdt': JsDateToken{.zone, -5, 0}
	'cst': JsDateToken{.zone, -6, 0}
	'edt': JsDateToken{.zone, -4, 0}
	'est': JsDateToken{.zone, -5, 0}
	'mdt': JsDateToken{.zone, -6, 0}
	'mst': JsDateToken{.zone, -7, 0}
	'pdt': JsDateToken{.zone, -7, 0}
	'pst': JsDateToken{.zone, -8, 0}
	't':   JsDateToken{.separator, 0, 0}
}

const js_date_none = max_i32

struct JsDateParser {
	text []u16
mut:
	at   int
	next JsDateToken
	// The numbers of the date, the month by its name, and whether they are year, month and day.
	date  []int
	month int = js_date_none
	iso   bool
	// The numbers of the time, and what `am` or `pm` adds to the hour.
	clock  []int
	offset int = js_date_none
	// The time zone: its sign, hours and minutes.
	zone_sign   int = js_date_none
	zone_hour   int = js_date_none
	zone_minute int = js_date_none
}

fn (p &JsDateParser) char() u16 {
	return if p.at < p.text.len { p.text[p.at] } else { u16(0) }
}

// js_date_letter: a character of a word. The two line terminators of Unicode are no white space there
// (IsWhiteSpace), only between words (IsWhiteSpaceOrLineTerminator).
fn js_date_letter(c u16) bool {
	return c >= `A` && (!is_js_space(rune(c)) || c in [u16(0x2028), 0x2029])
}

// scan reads a token.
fn (mut p JsDateParser) scan() JsDateToken {
	start := p.at
	c := p.char()
	if c == 0 {
		// Also for a character 0.
		return JsDateToken{
			kind:  .end
			value: -1
		}
	}
	if c >= `0` && c <= `9` {
		for p.char() == `0` {
			p.at++
		}
		mut n := 0
		mut digits := 0
		for p.char() >= `0` && p.char() <= `9` {
			if digits < 9 {
				n = n * 10 + int(p.char() - `0`)
			}
			digits++
			p.at++
		}
		return JsDateToken{.number, n, p.at - start}
	}
	if c in [u16(`:`), `-`, `+`, `.`, `)`] {
		p.at++
		return JsDateToken{.symbol, int(c), 1}
	}
	if js_date_letter(c) {
		mut word := []u8{}
		mut known := true
		for js_date_letter(p.char()) {
			if word.len < 3 {
				letter := p.char()
				known = known && letter < 0x80
				word << u8(if letter >= `A` && letter <= `Z` { letter + 32 } else { letter & 0x7f })
			}
			p.at++
		}
		length := p.at - start
		token := js_date_words[word.bytestr()] or { JsDateToken{} }
		if known && token.kind != .invalid && (length <= 3 || token.kind == .month) {
			return JsDateToken{token.kind, token.value, length}
		}
		return JsDateToken{.word, 0, length}
	}
	p.at++
	if is_js_space(rune(c)) {
		return JsDateToken{.space, -1, 1}
	}
	if c == `(` {
		mut balance := 1
		for balance > 0 && p.char() != 0 {
			if p.char() == `)` {
				balance--
			} else if p.char() == `(` {
				balance++
			}
			p.at++
		}
	}
	return JsDateToken{.unknown, -1, 1}
}

fn (mut p JsDateParser) take() JsDateToken {
	token := p.next
	p.next = p.scan()
	return token
}

fn (mut p JsDateParser) skip(c u8) bool {
	if p.next.is_symbol(c) {
		p.next = p.scan()
		return true
	}
	return false
}

// is_expecting: a number can be the next one of the time.
fn (p &JsDateParser) is_expecting(n int) bool {
	return match p.clock.len {
		1, 2 { n >= 0 && n <= 59 }
		3 { n >= 0 && n <= 999 }
		else { false }
	}
}

fn (mut p JsDateParser) add_clock(n int) bool {
	if p.clock.len >= 4 {
		return false
	}
	p.clock << n
	return true
}

fn (mut p JsDateParser) end_clock(n int) {
	p.add_clock(n)
	for p.clock.len < 4 {
		p.clock << 0
	}
}

fn (mut p JsDateParser) set_zone(hours int) {
	p.zone_sign = if hours < 0 { -1 } else { 1 }
	p.zone_hour = hours * p.zone_sign
	p.zone_minute = 0
}

// js_date_milliseconds is ReadMilliseconds: the first three digits of a fraction.
fn js_date_milliseconds(token JsDateToken) int {
	mut n := token.value
	match token.length {
		1 {
			n *= 100
		}
		2 {
			n *= 10
		}
		else {
			for length := math.min(token.length, 9); length > 3; length-- {
				n /= 10
			}
		}
	}
	return n
}

// iso_date ports ParseES5DateTime: the token to go on with, `end` when the text was a date of the
// ISO format.
fn (mut p JsDateParser) iso_date() JsDateToken {
	invalid := JsDateToken{}
	if p.next.is_sign() {
		sign := p.take()
		if !p.next.is_number(6) {
			return sign
		}
		year := p.take().value
		if sign.is_symbol(`-`) && year == 0 {
			return sign
		}
		p.date << if sign.is_symbol(`-`) { -year } else { year }
	} else if p.next.is_number(4) {
		p.date << p.take().value
	} else {
		return p.take()
	}
	if p.skip(`-`) {
		if !p.next.is_number(2) || p.next.value < 1 || p.next.value > 12 {
			return p.take()
		}
		p.date << p.take().value
		if p.skip(`-`) {
			if !p.next.is_number(2) || p.next.value < 1 || p.next.value > 31 {
				return p.take()
			}
			p.date << p.take().value
		}
	}
	if p.next.kind != .separator {
		if p.next.kind != .end {
			return p.take()
		}
	} else {
		p.take()
		if !p.next.is_number(2) || p.next.value > 24 {
			return invalid
		}
		midnight := p.next.value == 24
		p.clock << p.take().value
		if !p.skip(`:`) || !p.next.is_number(2) || p.next.value > 59
			|| (midnight && p.next.value > 0) {
			return invalid
		}
		p.clock << p.take().value
		if p.skip(`:`) {
			if !p.next.is_number(2) || p.next.value > 59 || (midnight && p.next.value > 0) {
				return invalid
			}
			p.clock << p.take().value
			if p.skip(`.`) {
				if p.next.kind != .number || (midnight && p.next.value > 0) {
					return invalid
				}
				p.clock << js_date_milliseconds(p.take())
			}
		}
		if p.next.kind == .zone && p.next.length == 1 && p.next.value == 0 {
			p.take()
			p.set_zone(0)
		} else if p.next.is_sign() {
			p.zone_sign = if p.take().is_symbol(`+`) { 1 } else { -1 }
			if p.next.is_number(4) {
				n := p.take().value
				if n / 100 > 23 || n % 100 > 59 {
					return invalid
				}
				p.zone_hour = n / 100
				p.zone_minute = n % 100
			} else {
				if !p.next.is_number(2) || p.next.value > 23 {
					return invalid
				}
				p.zone_hour = p.take().value
				if !p.skip(`:`) || !p.next.is_number(2) || p.next.value > 59 {
					return invalid
				}
				p.zone_minute = p.take().value
			}
		}
		if p.next.kind != .end {
			return invalid
		}
	}
	if p.zone_hour == js_date_none && p.clock.len == 0 {
		p.set_zone(0)
	}
	p.iso = true
	return JsDateToken{
		kind: .end
	}
}

// parse ports DateParser::Parse: false for a text that is not a date.
fn (mut p JsDateParser) parse() bool {
	p.next = p.scan()
	mut token := p.iso_date()
	if token.kind == .invalid {
		return false
	}
	mut has_number := p.date.len > 0
	for ; token.kind != .end; token = p.take() {
		match token.kind {
			.number {
				has_number = true
				n := token.value
				if p.skip(`:`) {
					if p.skip(`:`) {
						if p.clock.len > 0 {
							return false
						}
						p.clock << [n, 0]
					} else {
						if !p.add_clock(n) {
							return false
						}
						p.skip(`.`)
					}
				} else if p.skip(`.`) && p.is_expecting(n) {
					p.add_clock(n)
					if p.next.kind != .number {
						return false
					}
					p.end_clock(js_date_milliseconds(p.take()))
				} else if p.zone_hour != js_date_none && p.zone_minute == js_date_none && n >= 0 && n <= 59 {
					p.zone_minute = n
				} else if p.is_expecting(n) {
					p.end_clock(n)
					is_z := p.next.kind == .zone && p.next.length == 1 && p.next.value == 0
					if p.next.kind !in [.end, .space] && !is_z && !p.next.is_sign() {
						return false
					}
				} else {
					if p.date.len >= 3 {
						return false
					}
					p.date << n
					p.skip(`-`)
				}
			}
			.month, .zone, .separator, .am_pm, .word {
				if token.kind == .am_pm && p.clock.len > 0 {
					p.offset = token.value
				} else if token.kind == .month {
					p.month = token.value
					p.skip(`-`)
				} else if token.kind == .zone && has_number {
					p.set_zone(token.value)
				} else if has_number || p.next.kind == .number {
					// A word that means nothing can only be before the first number, and not next to it.
					return false
				}
			}
			else {
				if token.is_sign()
					&& ((p.zone_hour == 0 && p.zone_minute == 0) || p.clock.len > 0) {
					p.zone_sign = if token.is_symbol(`+`) { 1 } else { -1 }
					mut n := 0
					mut length := 0
					if p.next.kind == .number {
						number := p.take()
						n = number.value
						length = number.length
					}
					has_number = true
					if p.next.is_symbol(`:`) {
						p.zone_hour = n
						p.zone_minute = js_date_none
					} else if length in [1, 2] {
						p.zone_hour = n
						p.zone_minute = 0
					} else if length in [3, 4] {
						p.zone_hour = n / 100
						p.zone_minute = n % 100
					} else {
						return false
					}
				} else if (token.is_sign() || token.is_symbol(`)`)) && has_number {
					return false
				}
			}
		}
	}
	return true
}

// js_parse_date ports ParseDateTimeString: the time value of a text, NaN when it is not a date.
fn js_parse_date(text []u16) f64 {
	mut p := JsDateParser{
		text: text
	}
	if !p.parse() || p.date.len == 0 {
		return math.nan()
	}
	// DayComposer::Write: the numbers there are not are 1, the year too (2001).
	for p.date.len < 3 {
		p.date << 1
	}
	is_day := fn (n int) bool {
		return n >= 1 && n <= 31
	}
	mut year := 0
	mut month := p.month
	mut day := 0
	if month == js_date_none {
		if p.iso || !is_day(p.date[0]) {
			year, month, day = p.date[0], p.date[1], p.date[2]
		} else {
			month, day, year = p.date[0], p.date[1], p.date[2]
		}
	} else if !is_day(p.date[0]) {
		year, day = p.date[0], p.date[1]
	} else {
		day, year = p.date[0], p.date[1]
	}
	if !p.iso {
		if year >= 0 && year <= 49 {
			year += 2000
		} else if year >= 50 && year <= 99 {
			year += 1900
		}
	}
	if month < 1 || month > 12 || !is_day(day) {
		return math.nan()
	}
	// TimeComposer::Write.
	for p.clock.len < 4 {
		p.clock << 0
	}
	mut hour := p.clock[0]
	minute, second, ms := p.clock[1], p.clock[2], p.clock[3]
	if p.offset != js_date_none {
		if hour > 12 {
			return math.nan()
		}
		hour = hour % 12 + p.offset
	}
	if (hour > 23 || minute > 59 || second > 59 || ms > 999)
		&& (hour != 24 || minute != 0 || second != 0 || ms != 0) {
		return math.nan()
	}
	date := js_make_date(js_make_day(year, month - 1, day), js_make_time(hour, minute, second, ms))
	if p.zone_sign == js_date_none {
		return js_local_to_utc(date)
	}
	// TimeZoneComposer::Write, in 32 bits without a sign.
	hours := if p.zone_hour == js_date_none { u32(0) } else { u32(p.zone_hour) }
	minutes := if p.zone_minute == js_date_none { u32(0) } else { u32(p.zone_minute) }
	seconds := hours * 3600 + minutes * 60
	if seconds > 0x7fffffff {
		return math.nan()
	}
	return js_time_clip(date - f64(seconds) * p.zone_sign * 1000)
}
