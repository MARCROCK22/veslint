declare const instant: Temporal.Instant;
declare const duration: Temporal.Duration;
declare const time: Temporal.PlainTime;
declare const date: Temporal.PlainDate;
declare const yearMonth: Temporal.PlainYearMonth;
declare const dateTime: Temporal.PlainDateTime;
declare const zoned: Temporal.ZonedDateTime;
declare const amount: number;
declare const unit: 'hour' | 'day';
declare const anything: any;

// Units an Instant does not take.
instant.add({days: 1});
instant.add({day: 1} as any);
instant.add({days: 0});
instant.add({days: amount});
instant.subtract({weeks: 2, hours: 3});
instant.subtract({years: 1, months: 2});
instant.add('P1D');
instant.add('PT24H');
instant.add('-P1W');
instant.add('P1Y2M3W4DT5H6M7.008009010S');
instant.add(Temporal.Duration.from({days: 1}));
instant.add(new Temporal.Duration(0, 0, 0, 1));
instant.add(new Temporal.Duration(0, 0, 0, 0, 1));
instant.add({days: 1, /* keep */ hours: 2});
instant.add(({days: 2} as const));
instant.add({'days': 2});
instant.add({hours: 1.5});
instant.add({['days']: 1});
instant.add({...anything, days: 1});
instant?.add({days: 1});
Temporal.Now.instant().add({days: 7});
Temporal.Instant.from('2024-01-01T00:00Z').subtract({days: 7});
new Temporal.Instant(0n).add({days: -1});

// Units a Duration does not take.
duration.add({months: 1});
duration.add({days: 1});
duration.subtract('P1M');
Temporal.Duration.from('PT1H').add({weeks: 1});

// Units a PlainYearMonth does not take.
yearMonth.add({days: 1});
yearMonth.add({months: 1});
yearMonth.subtract({weeks: 1, hours: 2});
yearMonth.add('P1Y1D');

// relativeTo.
duration.round({largestUnit: 'month'});
duration.round({largestUnit: 'month', relativeTo: date});
duration.round({smallestUnit: 'weeks'});
duration.total('month');
duration.total({unit: 'year'});
duration.total({unit: 'year', relativeTo: undefined});
duration.total({unit: 'hour'});
Temporal.Duration.from({months: 1}).total('hour');
Temporal.Duration.from({months: 1}).round({largestUnit: 'day'});

// Options.
duration.round({});
duration.round(undefined as any);
duration.total({} as any);
duration.round({largestUnit: 'auto'});
duration.round({smallestUnit: 'fortnight' as any});
instant.round({smallestUnit: 'day' as any});
instant.round('hour');
instant.round('hours');
instant.round({} as any);
instant.round({largestUnit: 'hour'} as any);
instant.round({smallestUnit: 'hour', roundingIncrement: 5});
instant.round({smallestUnit: 'hour', roundingIncrement: 12});
instant.round({smallestUnit: 'minute', roundingIncrement: 1440});
instant.round({smallestUnit: 'minute', roundingIncrement: 0});
instant.round({smallestUnit: 'minute', roundingIncrement: 1.5});
instant.round({smallestUnit: 'minute', roundingIncrement: 1e10});
instant.round({smallestUnit: 'minute', roundingIncrement: '30' as any});
instant.round({smallestUnit: 'minute', roundingIncrement: amount});
instant.round({smallestUnit: 'minute', roundingMode: 'round' as any});
instant.round({smallestUnit: 'minute', roundingMode: 'halfEven'});
time.round({smallestUnit: 'minute', roundingIncrement: 60});
time.round({smallestUnit: 'minute', roundingIncrement: 30});
time.round('day' as any);
dateTime.round({smallestUnit: 'day', roundingIncrement: 2});
dateTime.round({smallestUnit: 'day'});
dateTime.round('month' as any);
zoned.round('hour');
zoned.round({smallestUnit: unit});
zoned.round({smallestUnit: 'week' as any});

// Differences.
instant.since(instant, {largestUnit: 'day'});
instant.until(instant, {largestUnit: 'hour'});
instant.until(instant, {largestUnit: 'minute', smallestUnit: 'hour'});
instant.until(instant, {smallestUnit: 'second', largestUnit: 'auto'});
time.since(time, {largestUnit: 'day' as any});
date.until(date, {largestUnit: 'hour' as any});
date.until(date, {largestUnit: 'month', smallestUnit: 'year'});
date.until(date, {smallestUnit: 'month'});
date.until(date, {smallestUnit: 'day', roundingIncrement: 100});
yearMonth.since(yearMonth, {largestUnit: 'day' as any});
yearMonth.since(yearMonth, {largestUnit: 'months'});
dateTime.until(dateTime, {largestUnit: 'years', smallestUnit: 'nanosecond', roundingIncrement: 1000});
dateTime.until(dateTime, {largestUnit: 'years', smallestUnit: 'nanosecond', roundingIncrement: 500});
dateTime.until(dateTime, {largestUnits: 'years'} as any);
zoned.since(zoned, {largestUnit: 'eon' as any});
zoned.since(zoned, {} );
zoned.since(zoned, {...anything});

// Not a Temporal value.
anything.add({days: 1});
new Set<{days: number}>().add({days: 1});
{
	const list = {add(_: object) {}};
	list.add({days: 1});
}
function generic<T extends Temporal.Instant>(value: T, optional?: Temporal.Instant): void {
	value.add({days: 1});
	optional?.add({days: 1});
	optional!.add({days: 1});
	(value as Temporal.Instant).add({days: 1});
}
const local = Temporal.Now.instant();
local.add({days: 1});
instant.add({days: 1n} as any);
instant.add({days: '1'} as any);
instant['add']({days: 1});
instant.add({days: 1}, anything);
instant.add();
