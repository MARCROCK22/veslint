declare const value: any;
{
	Temporal.Instant.fromEpochMilliseconds(0).add({days: -2});
}
{
	const days = 1 + 1; Temporal.Instant.fromEpochMilliseconds(0).add({days});
}
{
	const days = 2; Temporal.Instant.fromEpochMilliseconds(0).add({days});
}
{
	const days = 2; Temporal.Instant.fromEpochMilliseconds(0).add({days /* keep */});
}
{
	Temporal.Instant.fromEpochMilliseconds(0).subtract({/* before */ "days": (/* keep */ 2) /* after */});
}
{
	Temporal.Duration.from({hours: 1}).total({/* keep */ smallestUnit: "hours"} as any);
}
{
	Temporal.Duration.from({hours: 1}).total({/* keep */ smallestUnit: "hours"});
}
{
	Temporal.Duration.from({hours: 1}).round({unit: "minute", roundingIncrement: 15});
}
{
	Temporal.Duration.from({hours: 1}).total({"smallestUnit" /* keep */: "hours"});
}
{
	Temporal.Duration.from({hours: 1}).total({smallestUnit: "invalid", smallestUnit: "hour"});
}
{
	const smallestUnit = "hours"; Temporal.Duration.from({hours: 1}).total({/* before */ smallestUnit /* after */});
}
{
	const unit = "minutes"; Temporal.Duration.from({hours: 1}).round({unit, roundingIncrement: 15});
}
{
	const smallestUnit = "hours"; Temporal.Duration.from({hours: 1}).total({smallestUnit: "invalid", smallestUnit});
}
{
	const days = 2; (value as Temporal.Instant)!.add(({days} satisfies Temporal.DurationLike));
}
{
	const days = 2; (value as Temporal.Instant).add({days: days as number});
}
{
	function run(value: Temporal.Duration) { value.round({unit: "minutes"}); }
}
{
	const unit = "minutes" as const; (value as Temporal.Duration).round(({/* keep */ unit} satisfies Temporal.DurationRoundTo));
}
{
	const smallestUnit: string = "hours"; (value as Temporal.Duration).total({smallestUnit});
}
{
	const unit = "minute"; (value as Temporal.Instant)?.round?.({unit /* trailing */});
}
{
	new Temporal.Instant(0n).add({days: 1});
}
{
	Temporal.Duration.from({hours: 1}).round({unit: "minute"});
}
{
	Temporal.Instant.fromEpochMilliseconds(0).add("P1D");
}
{
	Temporal.Instant.fromEpochMilliseconds(0).add(Temporal.Duration.from({days: 1}));
}
{
	Temporal.Instant.fromEpochMilliseconds(0).add({days: 1, hours: 1});
}
{
	Temporal.Instant.fromEpochMilliseconds(0).add({days: 375299968947542});
}
{
	Temporal.Instant.fromEpochMilliseconds(0).add({days: 375299968947541});
}
{
	Temporal.Instant.fromEpochMilliseconds(0).add({days: 1 /* preserve */ + 1});
}
{
	Temporal.Instant.fromEpochMilliseconds(0).add({days: - /* preserve */ 1});
}
{
	Temporal.Duration.from({hours: 1}).total({smallestUnit: "month"});
}
{
	Temporal.Duration.from({hours: 1}).total({smallestUnit: "invalid"});
}
{
	Temporal.Duration.from({hours: 1}).round({unit: "minute", roundingIncrement: 7});
}
{
	Temporal.Duration.from({hours: 1}).round({smallestUnit: undefined, unit: "minute"});
}
{
	const smallestUnit = "month"; Temporal.Duration.from({hours: 1}).total({smallestUnit});
}
{
	const unit = "minute"; Temporal.Duration.from({hours: 1}).round({unit, roundingIncrement: 7});
}
{
	let smallestUnit = "hours"; smallestUnit = "invalid"; Temporal.Duration.from({hours: 1}).total({smallestUnit});
}
{
	Temporal.PlainYearMonth.from("2024-01").add({days: 1});
}
{
	Temporal.Duration.from({months: 1}).round({smallestUnit: "invalid", roundingIncrement: 0});
}
{
	Temporal.Duration.from({months: 1}).round({unit: "month", roundingIncrement: 0});
}
{
	Temporal.Duration.from({months: 1}).round({});
}
{
	Temporal.Duration.from({months: 1}).round({largestUnit: "hour", smallestUnit: "day"});
}
{
	Temporal.Duration.from({months: 1}).round({smallestUnit: "hour", roundingIncrement: 24});
}
