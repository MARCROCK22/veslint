module browserslist

import math

// The numbers and dates of JavaScript that the queries need.

fn is_digit(c u8) bool {
	return c >= `0` && c <= `9`
}

// parse_int ports parseInt of a text that starts with a digit: NaN for any other.
fn parse_int(text string) f64 {
	mut end := 0
	for end < text.len && is_digit(text[end]) {
		end++
	}
	return if end == 0 { math.nan() } else { decimal(text[..end]) }
}

// parse_float ports parseFloat of a text without a sign or an exponent.
fn parse_float(text string) f64 {
	mut end := 0
	mut digits := 0
	mut dots := 0
	for end < text.len {
		if is_digit(text[end]) {
			digits++
		} else if text[end] == `.` && dots == 0 {
			dots++
		} else {
			break
		}
		end++
	}
	return if digits == 0 { math.nan() } else { decimal(text[..end]) }
}

// decimal is the number of digits with at most a point: the closest one, as the quotient of two
// numbers that are exact.
fn decimal(text string) f64 {
	integer := text.all_before('.')
	fraction := if text.contains('.') { text.all_after('.') } else { '' }
	if integer.len + fraction.len > 15 {
		return text.f64()
	}
	mut value := f64(0)
	mut scale := f64(1)
	for c in integer {
		value = value * 10 + f64(c - `0`)
	}
	for c in fraction {
		value = value * 10 + f64(c - `0`)
		scale *= 10
	}
	return value / scale
}

const day_ms = i64(86400000)

fn floor_div(a i64, b i64) i64 {
	return if a >= 0 { a / b } else { -((b - 1 - a) / b) }
}

// days_from_civil is how many days there are from 1970-01-01 to a date.
fn days_from_civil(year i64, month int, day int) i64 {
	y := if month <= 2 { year - 1 } else { year }
	era := floor_div(y, 400)
	yoe := y - era * 400
	shifted := if month > 2 { month - 3 } else { month + 9 }
	doy := i64((153 * shifted + 2) / 5 + day - 1)
	return era * 146097 + yoe * 365 + yoe / 4 - yoe / 100 + doy - 719468
}

fn civil_from_days(days i64) (i64, int, int) {
	z := days + 719468
	era := floor_div(z, 146097)
	doe := z - era * 146097
	yoe := (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365
	doy := doe - (365 * yoe + yoe / 4 - yoe / 100)
	mp := int((5 * doy + 2) / 153)
	day := int(doy) - (153 * mp + 2) / 5 + 1
	month := if mp < 10 { mp + 3 } else { mp - 9 }
	return yoe + era * 400 + if month <= 2 { i64(1) } else { 0 }, month, day
}

// add_months ports `date.setMonth(date.getMonth() + months)`, with the offset of the local time (in
// milliseconds) of today for any date.
fn add_months(date i64, months int, offset i64) i64 {
	local := date + offset
	days := floor_div(local, day_ms)
	year, month, day := civil_from_days(days)
	total := year * 12 + month - 1 + months
	first := days_from_civil(floor_div(total, 12), int(total - floor_div(total, 12) * 12) + 1, 1)
	return (first + day - 1) * day_ms + (local - days * day_ms) - offset
}

// date_of_text is `new Date(text)` for the `YYYY-MM-DD` of a query: a day the month does not have is
// of the next one, and none for one no month has.
fn date_of_text(text string) ?i64 {
	month := text[5..7].int()
	day := text[8..10].int()
	if month < 1 || month > 12 || day < 1 || day > 31 {
		return none
	}
	return (days_from_civil(text[..4].i64(), month, 1) + day - 1) * day_ms
}

// last_day_of_year is `new Date(`${year}-12-31`)`: a year without 4 digits is read as V8 reads any
// date, where the first number is the month when it can be one.
fn last_day_of_year(year string) ?i64 {
	if year.len == 4 {
		return days_from_civil(year.i64(), 12, 31) * day_ms
	}
	value := parse_int(year)
	if value >= 1 && value <= 12 {
		return days_from_civil(2031, int(value), 12) * day_ms
	}
	if (value >= 13 && value <= 31) || value > 275759 {
		return none
	}
	full := if value < 50 {
		value + 2000
	} else if value < 100 {
		value + 1900
	} else {
		value
	}
	return days_from_civil(i64(full), 12, 31) * day_ms
}
