// Writes rules/static_time_zones.v: the time zones of the reference Node (its ICU), which V8 uses for
// the local time of a Date, for rules/static_timezone.v.
//
//   node tools/gen_time_zones.mjs TZDATA.ZI WINDOWSZONES.XML > rules/static_time_zones.v
//
// TZDATA.ZI is /usr/share/zoneinfo/tzdata.zi, only read for the names of the zones (with the package
// tzdata-legacy, so that the C library knows the old ones too: ICU drops a name of three or four letters
// whose offset is not the one the C library gives). WINDOWSZONES.XML is
// common/supplemental/windowsZones.xml of the CLDR of the ICU of Node.
// ICU gives no way to read its data, so each zone is made the one of this process and its offsets are
// asked for day by day, from a local time, which V8 does not cache: a change of offset is then found
// to the second.
import { readFileSync } from 'node:fs';

const [tzdata, windows] = process.argv.slice(2);
const names = new Set(Intl.supportedValuesOf('timeZone'));
for (const line of readFileSync(tzdata, 'utf8').split('\n')) {
	const fields = line.split(' ');
	if (fields[0] === 'Z') names.add(fields[1]);
	if (fields[0] === 'L') names.add(fields[2]);
}
// Names only ICU knows (icu/source/tools/tzcode/icuzones).
const links = {
	ACT: 'Australia/Darwin',
	AET: 'Australia/Sydney',
	AGT: 'America/Argentina/Buenos_Aires',
	ART: 'Africa/Cairo',
	AST: 'America/Anchorage',
	BET: 'America/Sao_Paulo',
	BST: 'Asia/Dhaka',
	CAT: 'Africa/Harare',
	CNT: 'America/St_Johns',
	CST: 'America/Chicago',
	CTT: 'Asia/Shanghai',
	EAT: 'Africa/Addis_Ababa',
	ECT: 'Europe/Paris',
	IET: 'America/Indianapolis',
	IST: 'Asia/Calcutta',
	JST: 'Asia/Tokyo',
	MIT: 'Pacific/Apia',
	NET: 'Asia/Yerevan',
	NST: 'Pacific/Auckland',
	PLT: 'Asia/Karachi',
	PNT: 'America/Phoenix',
	PRT: 'America/Puerto_Rico',
	PST: 'America/Los_Angeles',
	SST: 'Pacific/Guadalcanal',
	VST: 'Asia/Saigon',
};

const day = 86400;
const first = Date.UTC(1700, 0, 1) / 1000;
const last = Date.UTC(2200, 0, 1) / 1000;
const limit = 2 ** 31;

/** The offset of a local time, given as seconds: the one before the change for a time that is twice or never. */
function offsetOfLocal(local) {
	const d = new Date(local * 1000);
	const utc = new Date(d.getUTCFullYear(), d.getUTCMonth(), d.getUTCDate(), d.getUTCHours(), d.getUTCMinutes(), d.getUTCSeconds());
	return local - utc.getTime() / 1000;
}

const nameOf = (time) => {
	const text = new Date(time * 1000).toString();
	return text.slice(text.indexOf('(') + 1, -1);
};

/** The first number in (low, high] for which `changed` is true. */
function search(low, high, changed) {
	while (high - low > 1) {
		const middle = Math.floor((low + high) / 2);
		if (changed(middle)) high = middle;
		else low = middle;
	}
	return high;
}

/** The changes of the offset, as [time in UTC, offset after it]. */
function offsets() {
	const changes = [];
	let current = offsetOfLocal(first);
	const initial = current;
	for (let at = first; at < last; at += day) {
		let from = at;
		for (;;) {
			const next = offsetOfLocal(at + day);
			if (next === current) break;
			// The first offset that is another one: there may be two changes in a day.
			const local = search(from, at + day, (t) => offsetOfLocal(t) !== current);
			const after = offsetOfLocal(local);
			changes.push([local - Math.max(current, after), after]);
			current = after;
			from = local;
		}
	}
	return [initial, changes];
}

/** The name of the zone at each time of 1970 to 2038: [time it starts, name]. */
function namesOfTimes() {
	const out = [[0, nameOf(0)]];
	for (let at = 0; at < limit; at += day) {
		const next = Math.min(at + day, limit - 1);
		if (nameOf(next) !== out.at(-1)[1]) {
			const start = search(at, next, (t) => nameOf(t) !== out.at(-1)[1]);
			out.push([start, nameOf(start)]);
		}
	}
	return out;
}

const fieldsOf = (local) => {
	const d = new Date(local * 1000);
	return { year: d.getUTCFullYear(), month: d.getUTCMonth(), date: d.getUTCDate(), weekday: d.getUTCDay(), time: local - Math.floor(local / day) * day };
};

/** The time of the rule in a year: the first weekday from a day of a month on, at a local time. */
function timeOfRule(rule, year, before) {
	const start = Date.UTC(year, rule.month, rule.date) / 1000;
	const weekday = new Date(start * 1000).getUTCDay();
	return start + ((rule.weekday - weekday + 7) % 7) * day + rule.time - before;
}

/** The rule that a change follows every year: month, first day it can be, weekday and local time. */
function ruleOf(times, before) {
	for (const shift of [0, 1, -1]) {
		const all = times.map((time) => fieldsOf(time + before + shift * day));
		const { month, weekday, time } = all[0];
		if (!all.every((f) => f.month === month && f.weekday === weekday && f.time === time)) continue;
		const rule = { month, weekday, time: time - shift * day, date: Math.min(...all.map((f) => f.date)) };
		if (Math.max(...all.map((f) => f.date)) - rule.date <= 6) return rule;
	}
	return null;
}

/** The part of the changes that a yearly rule gives: [changes before it, year it starts, its two halves]. */
function finalRule(changes) {
	const tail = changes.filter(([time]) => time >= Date.UTC(2150, 0, 1) / 1000);
	if (tail.length === 0) return [changes, null];
	const halves = [0, 1].map((i) => {
		const own = tail.filter((_, k) => k % 2 === i);
		const before = tail[1 - i][1];
		return { rule: ruleOf(own.map(([time]) => time), before), before, after: own[0][1] };
	});
	if (halves.some((half) => half.rule === null)) throw new Error(`${process.env.TZ}: no yearly rule`);
	const given = (year) => halves.map((half) => [timeOfRule(half.rule, year, half.before), half.after]).sort((a, b) => a[0] - b[0]);
	let count = changes.length;
	let year = 2199;
	while (count >= 2 && JSON.stringify(changes.slice(count - 2, count)) === JSON.stringify(given(year))) {
		count -= 2;
		year--;
	}
	if (year > 2140) throw new Error(`${process.env.TZ}: the yearly rule does not hold`);
	return [changes.slice(0, count), year + 1, halves];
}

const base36 = (n) => n.toString(36);

function zone(name) {
	process.env.TZ = name;
	const [initial, changes] = offsets();
	const spans = namesOfTimes();
	const present = [...new Set(spans.map(([, text]) => text))];
	if (present.length > 2) throw new Error(`${name}: ${present}`);
	// The standard name is the one of the time without an advance: the lower of the two offsets.
	const offsetAt = (time) => (changes.findLast(([start]) => start <= time) ?? [0, initial])[1];
	let [standard, daylight = ''] = present;
	if (daylight !== '') {
		const lowest = (text) => Math.min(...spans.filter(([, own]) => own === text).map(([start]) => offsetAt(start)));
		if (lowest(daylight) < lowest(standard)) [standard, daylight] = [daylight, standard];
	}
	const [explicit, from, halves] = finalRule(changes);
	const isDaylight = (time) => time >= 0 && time < limit && spans.findLast(([start]) => start <= time)[1] === daylight;
	// Each change of the offset or of the name, which can already be the one of the daylight saving time
	// at the first of the times that have a name of their own (0).
	const end = from === null ? Infinity : Date.UTC(from, 0, 1) / 1000;
	const times = new Set([...explicit.map(([time]) => time), ...spans.map(([start]) => start).filter((time) => time < end && time >= 0)]);
	const types = [];
	const typeOf = (offset, advanced) => {
		const type = offset + (advanced ? '*' : '');
		if (!types.includes(type)) types.push(type);
		if (types.length > 26) throw new Error(`${name}: too many offsets`);
		return String.fromCharCode(65 + types.indexOf(type));
	};
	let text = typeOf(initial, false);
	let previous = -1e10;
	for (const time of [...times].sort((a, b) => a - b)) {
		const delta = time - previous;
		const type = typeOf(offsetAt(time), isDaylight(time));
		if (type === text.at(-1)) continue;
		text += (delta % 3600 === 0 ? base36(delta / 3600) : '.' + base36(delta)) + type;
		previous = time;
	}
	const rule = from === null ? '' : [from, ...halves.map(({ rule: { month, date, weekday, time }, after }, i) => {
		const advanced = isDaylight(timeOfRule(halves[i].rule, 2037, halves[i].before) + 1);
		return `${month}.${date}.${weekday}.${time}.${typeOf(after, advanced)}`;
	})].join(' ');
	return [standard, daylight, types.join(' '), text, rule].join('|');
}

const zones = new Map();
for (const name of [...names].sort()) {
	const data = zone(name);
	if (!zones.has(data)) zones.set(data, []);
	zones.get(data).push(name);
}

/** The name of a zone the C library knows nothing of, which has the offset the library gives: 0. */
const fixed = [];
for (const [name, link] of Object.entries(links)) {
	if (names.has(name)) continue;
	process.env.TZ = name;
	const standard = nameOf(0);
	if (![...zones].some(([data, ids]) => ids.includes(link) && data.startsWith(`${standard}|`))) {
		throw new Error(`${name} is not ${link}`);
	}
	fixed.push(`${name}=${link}`);
}

const territories = new Map();
for (const [, other, territory, type] of readFileSync(windows, 'utf8').matchAll(/<mapZone other="([^"]*)" territory="([^"]*)" type="([^"]*)"/g)) {
	if (!territories.has(other)) territories.set(other, []);
	const zoneName = type.split(' ')[0];
	const all = territories.get(other);
	if (territory === '001') all.unshift(zoneName);
	else if (zoneName !== all[0]) all.push(`${territory}=${zoneName}`);
}

if (!territories.size) throw new Error(`no zones of Windows in ${windows}`);

const quote = (text) => {
	if (/['\\$]/.test(text)) throw new Error(`a character V reads in a string: ${text}`);
	return text;
};
const lines = [...zones].map(([data, ids]) => quote(`${ids.join(' ')}|${data}`));
process.stdout.write(`// Code generated by tools/gen_time_zones.mjs; DO NOT EDIT.

module rules

// The time zones of Node ${process.version} (ICU ${process.versions.icu}, tz ${process.versions.tz}), one for each line, for
// static_timezone.v: its names, the names of its standard and its daylight saving time, its offsets
// in seconds (with a \`*\` when it has the second name), its changes of offset (each one the time since the one
// before, in hours or, after a \`.\`, in seconds, in base 36, and the letter of the offset; the first
// one since -10000000000), and the year from which two changes are every year, each one with its month, the first
// day it can be, its weekday, its local time and the letter of its offset.
const js_time_zones = '${lines.join('\n')}'

// The names of zones that ICU has and the C library does not.
const js_zone_links = '${fixed.map(quote).join('\n')}'

// The zone of each one of Windows (CLDR), and the ones it has in some territories.
const js_windows_zones = '${[...territories].map(([name, all]) => quote(`${name}|${all.join('|')}`)).join('\n')}'
`);
