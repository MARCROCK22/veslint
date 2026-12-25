declare const zoned: Temporal.ZonedDateTime;
declare const dateTime: Temporal.PlainDateTime;
declare const date: Temporal.PlainDate;
declare const time: Temporal.PlainTime;
declare const maybe: Temporal.ZonedDateTime | undefined;
declare const either: Temporal.ZonedDateTime | Temporal.PlainDateTime;
declare const anything: any;
declare const holder: {zoned: Temporal.ZonedDateTime; get(): Temporal.ZonedDateTime};

// Direct conversions.
Temporal.Instant.from(zoned as any);
Temporal.PlainDate.from(zoned);
Temporal.PlainDate.from(dateTime);
Temporal.PlainTime.from(dateTime);
Temporal.PlainTime.from(zoned);
Temporal.PlainDateTime.from(zoned);
Temporal.PlainDateTime.from(dateTime);
Temporal.PlainDateTime.from(date);
Temporal.PlainDate.from(either);
Temporal.PlainDate.from(maybe!);
Temporal.PlainDate.from(anything);
Temporal.PlainDate.from(zoned, {overflow: 'reject'});
Temporal.PlainDate.from(...[zoned] as const);
Temporal.PlainDate?.from(zoned);
Temporal.PlainDate.from?.(zoned);
Temporal.PlainDate['from'](zoned);
Temporal.PlainDate.from(holder.zoned);
Temporal.PlainDate.from(holder.get());
Temporal.PlainDate.from((anything, zoned));
Temporal.PlainDate.from(anything ? zoned : zoned);
Temporal.PlainDate.from(zoned as Temporal.ZonedDateTime);
Temporal.PlainDate.from((zoned satisfies Temporal.ZonedDateTime));
Temporal.PlainDate.from(<Temporal.ZonedDateTime>zoned);
Temporal.PlainDate.from(new Temporal.ZonedDateTime(0n, 'UTC'));
Temporal.PlainDate.from(Temporal.Now.zonedDateTimeISO());
Temporal.PlainTime.from(Temporal.Now.plainDateTimeISO());
Temporal.PlainTime.from(Temporal.PlainDateTime.from('2024-01-01'));
Temporal.PlainDate.from(/* keep */ zoned);
Temporal.PlainDate.from((/* keep */ zoned));
Temporal.PlainDate.from(zoned).toString();
typeof Temporal.PlainDate.from(zoned);
typeof(Temporal.PlainDate.from(zoned));
async function wait() { return Temporal.PlainDate.from(await Promise.resolve(zoned)); }

// Epochs.
Temporal.Instant.fromEpochMilliseconds(zoned.epochMilliseconds);
Temporal.Instant.fromEpochNanoseconds(zoned.epochNanoseconds);
Temporal.Instant.fromEpochNanoseconds((zoned.epochNanoseconds)!);
Temporal.Instant.fromEpochMilliseconds(zoned.epochNanoseconds as any);
Temporal.Instant.fromEpochMilliseconds(Number(zoned.epochMilliseconds));
new Temporal.Instant(zoned.epochNanoseconds);

// Serialization.
Temporal.Instant.from(zoned.toString());
Temporal.PlainDate.from(zoned.toString());
Temporal.PlainTime.from(dateTime.toJSON());
Temporal.PlainDate.from(zoned.toString({calendarName: 'never'}));
Temporal.PlainDate.from(zoned?.toString());
Temporal.PlainDate.from(date.toString());

// Fields.
new Temporal.PlainDate(zoned.year, zoned.month, zoned.day);
new Temporal.PlainDate(zoned.year, zoned.month, zoned.day, zoned.calendarId);
new Temporal.PlainDate(zoned.year, zoned.day, zoned.month);
new Temporal.PlainDate(zoned.year, zoned.month, dateTime.day);
new Temporal.PlainDate(zoned.year, zoned.month, 1);
new Temporal.PlainTime(zoned.hour, zoned.minute, zoned.second, zoned.millisecond, zoned.microsecond, zoned.nanosecond);
new Temporal.PlainTime(zoned.hour, zoned.minute);
new Temporal.PlainDateTime(zoned.year, zoned.month, zoned.day, zoned.hour, zoned.minute, zoned.second, zoned.millisecond, zoned.microsecond, zoned.nanosecond);
Temporal.PlainDate.from({year: dateTime.year, month: dateTime.month, day: dateTime.day});
Temporal.PlainDate.from({year: dateTime.year, monthCode: dateTime.monthCode, day: dateTime.day, calendar: dateTime.calendarId});
Temporal.PlainDate.from({year: dateTime.year, month: dateTime.month, monthCode: dateTime.monthCode, day: dateTime.day});
Temporal.PlainDate.from({'year': dateTime.year, 'month': dateTime.month, day: dateTime.day!, calendar: (dateTime.calendarId)});
Temporal.PlainDate.from({year: dateTime.year, month: dateTime.month, day: dateTime.day, ...anything});
Temporal.PlainDate.from({['year']: dateTime.year, month: dateTime.month, day: dateTime.day});
Temporal.PlainDate.from({year: dateTime.year, month: dateTime.month, day: dateTime.day /* keep */});
Temporal.PlainTime.from({hour: zoned.hour, minute: zoned.minute, second: zoned.second, millisecond: zoned.millisecond, microsecond: zoned.microsecond, nanosecond: zoned.nanosecond});
Temporal.PlainTime.from({hour: time.hour, minute: time.minute, second: time.second, millisecond: time.millisecond, microsecond: time.microsecond, nanosecond: time.nanosecond});
Temporal.PlainDate.from({year: holder.zoned.year, month: holder.zoned.month, day: holder.zoned.day});
Temporal.PlainDate.from({year: holder.get().year, month: holder.get().month, day: holder.get().day});
new Temporal.PlainDate(maybe!.year, maybe!.month, maybe!.day);

// Where the text goes.
const first = 1
new Temporal.PlainDate((zoned).year, (zoned).month, (zoned).day)
const second = 2
Temporal.PlainDate.from((zoned as Temporal.ZonedDateTime))
new (Temporal.PlainDate.from(zoned) as any)();
new (Temporal.PlainDate.from(zoned) as any);
Temporal.PlainDate.from({} as any);
{
	const Temporal = anything;
	Temporal.PlainDate.from(zoned);
}
const alias = Temporal.Now.zonedDateTimeISO();
Temporal.PlainDate.from(alias);
let changing = Temporal.Now.zonedDateTimeISO();
changing = anything;
Temporal.PlainDate.from(changing);
export {first, second, wait};
