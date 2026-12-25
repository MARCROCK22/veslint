declare const locale: string;
declare const dynamicOption: string;
declare const date: Date;
declare const maybeDate: Date | undefined;
declare const amount: number;
declare const bigAmount: bigint;
declare const text: string;
declare const bytes: Uint8Array;
declare const unknownValue: any;
declare const mixed: Date | number;
declare const objectOptions: Intl.NumberFormatOptions;

// Names, with their suggestion.
new Intl.NumberFormat(locale, {minimumFractionDigit: 2});
new Intl.NumberFormat(locale, {'minimumFractionDigit': 2});
new Intl.NumberFormat(locale, {['minimumFractionDigit']: 2});
new Intl.NumberFormat(locale, {currencydisplay: 'code', style: 'currency', currency: 'EUR'});
new Intl.NumberFormat(locale, {styel: 'percent'});
new Intl.NumberFormat(locale, {styel: 'percent', style: 'percent'});
const minimumFractionDigit = 2;
new Intl.NumberFormat(locale, {minimumFractionDigit});
new Intl.NumberFormat(locale, {/* keep */ minimumFractionDigit: 2});
new Intl.NumberFormat(locale, {['minimumFractionDigit' /* keep */]: 2});
new Intl.NumberFormat(locale, {completelyDifferent: 2});
new Intl.DateTimeFormat(locale, {hour: 'numeric', minutes: '2-digit', timeZoneNames: 'short'});
new Intl.DateTimeFormat(locale, {'háur': 'numeric', héur: 'numeric'});
new Intl.DurationFormat(locale, {hoursdisplay: 'auto', minute: 'long'});

// Values.
new Intl.NumberFormat(locale, {style: 'money'});
new Intl.NumberFormat(locale, {style: 'currency', currency: 'EURO'});
new Intl.NumberFormat(locale, {style: 'unit', unit: 'kilometer-per-hours'});
new Intl.NumberFormat(locale, {style: 'unit', unit: 'kilometer-per-hour', unitDisplay: `narrow`});
new Intl.NumberFormat(locale, {numberingSystem: 'la'});
new Intl.NumberFormat(locale, {numberingSystem: 'latn-x'});
new Intl.NumberFormat(locale, {useGrouping: 'never'});
new Intl.NumberFormat(locale, {useGrouping: true});
new Intl.NumberFormat(locale, {useGrouping: null as any});
new Intl.NumberFormat(locale, {useGrouping: 0 as any});
new Intl.NumberFormat(locale, {minimumIntegerDigits: 0, minimumFractionDigits: 101});
new Intl.NumberFormat(locale, {minimumIntegerDigits: '3' as any, minimumFractionDigits: 1.9});
new Intl.NumberFormat(locale, {minimumIntegerDigits: 3n as any});
new Intl.NumberFormat(locale, {minimumIntegerDigits: Symbol.iterator as any, style: Symbol.iterator as any});
new Intl.NumberFormat(locale, {minimumIntegerDigits: true as any, maximumFractionDigits: null as any});
new Intl.NumberFormat(locale, {roundingIncrement: 3 as any});
new Intl.NumberFormat(locale, {style: undefined, currency: undefined});
new Intl.NumberFormat(locale, {style: dynamicOption as 'percent'});
new Intl.NumberFormat(locale, {style: ('money') as any satisfies string});

// Digits.
new Intl.NumberFormat(locale, {minimumFractionDigits: 3, maximumFractionDigits: 2});
new Intl.NumberFormat(locale, {minimumSignificantDigits: 3, maximumSignificantDigits: 2});
new Intl.NumberFormat(locale, {maximumSignificantDigits: 2, maximumFractionDigits: 2, minimumFractionDigits: 200});
new Intl.NumberFormat(locale, {maximumSignificantDigits: 2, maximumFractionDigits: 2, roundingPriority: 'morePrecision'});
new Intl.NumberFormat(locale, {maximumSignificantDigits: 2, maximumFractionDigits: 2, roundingPriority: dynamicOption as 'auto'});
new Intl.NumberFormat(locale, {roundingIncrement: 5, maximumFractionDigits: 2, minimumFractionDigits: 2});
new Intl.NumberFormat(locale, {roundingIncrement: 5, maximumFractionDigits: 2, minimumFractionDigits: 1});
new Intl.NumberFormat(locale, {roundingIncrement: 5, maximumSignificantDigits: 2});
new Intl.NumberFormat(locale, {roundingIncrement: 5, roundingPriority: 'lessPrecision'});
new Intl.NumberFormat(locale, {roundingIncrement: 5, notation: 'compact'});
new Intl.NumberFormat(locale, {roundingIncrement: 5, notation: 'compact', maximumFractionDigits: amount});
new Intl.NumberFormat(locale, {compactDisplay: 'long'});
new Intl.NumberFormat(locale, {compactDisplay: 'long', notation: 'compact'});
new Intl.PluralRules(locale, {type: 'ordinals' as any, minimumFractionDigits: 3, maximumFractionDigits: 2});

// Styles and their companions.
new Intl.NumberFormat(locale, {style: 'currency'});
new Intl.NumberFormat(locale, {style: 'unit', currency: 'EUR'});
new Intl.NumberFormat(locale, {currencyDisplay: 'code', unitDisplay: 'long'});
new Intl.NumberFormat(locale, {style: 'currency', currency: dynamicOption});
new Intl.DisplayNames(locale, {} as any);
new Intl.DisplayNames(locale, {type: 'region', languageDisplay: 'dialect'});
new Intl.DisplayNames(locale, {type: undefined as any});

// Dates.
new Intl.DateTimeFormat(locale, {dateStyle: 'full', weekday: 'long', formatMatcher: 'basic'});
new Intl.DateTimeFormat(locale, {timeStyle: 'full', dateStyle: undefined, hour: 'numeric'});
new Intl.DateTimeFormat(locale, {hour12: false, hourCycle: 'h23'});
new Intl.DateTimeFormat(locale, {hour12: undefined, hourCycle: 'h25' as any});
new Intl.DateTimeFormat(locale, {fractionalSecondDigits: 4 as any, timeZone: 'Nowhere/City', calendar: 'x'});
date.toLocaleDateString(locale, {timeStyle: 'short'});
date.toLocaleTimeString(locale, {dateStyle: 'short'});
date.toLocaleString(locale, {dateStyle: 'short', timeStyle: 'short'});
date.toLocaleDateString(locale, {month: 'longer' as any});
maybeDate?.toLocaleDateString(locale, {timeStyle: 'short'});
(maybeDate!).toLocaleDateString(locale, {timeStyle: 'short'});
new Date()['toLocaleDateString'](locale, {timeStyle: 'short'});

// Durations.
new Intl.DurationFormat(locale, {hours: 'numeric', minutes: 'long'});
new Intl.DurationFormat(locale, {milliseconds: 'numeric', microseconds: 'long', nanosecondsDisplay: 'always'});
new Intl.DurationFormat(locale, {style: 'digital', minutes: 'short'});
new Intl.DurationFormat(locale, {style: 'digital', millisecondsDisplay: 'always'});
new Intl.DurationFormat(locale, {hours: 'numeric', minutes: dynamicOption as 'numeric', seconds: 'long'});
new Intl.DurationFormat(locale, {years: 'numeric' as any, fractionalDigits: 10 as any});

// The other constructors.
new Intl.Collator(locale, {sensitivity: 'bases' as any, numeric: 'no' as any, collation: 'phonebk'});
new Intl.ListFormat(locale, {type: 'and' as any, style: 'narrow'});
new Intl.RelativeTimeFormat(locale, {numeric: 'never' as any});
new Intl.Segmenter(locale, {granularity: 'words' as any});
new Intl.Locale('en', {language: 'engl', script: 'Lat', region: '12', variants: 'abc'} as any);
new Intl.Locale('en', {language: 'en', script: 'Latn', region: '419', variants: '1996-Fonipa-FONIPA'} as any);
new Intl.Locale('en', {firstDayOfWeek: '8', localeMatcher: 'lookup'} as any);
new Intl.Locale('en', {firstDayOfWeek: 'mon', variants: '1996-fonipa'} as any);
new Intl.Locale('en', {firstDayOfWeek: 7, hourCycle: 'h24'} as any);
Intl.NumberFormat(locale, {style: 'money' as any});
Intl.DateTimeFormat(locale, {dateStyle: 'huge' as any});
Intl.Collator(locale, {usage: 'find' as any});
Intl?.Collator?.(locale, {usage: 'find' as any});
Intl?.Collator(locale, {usage: 'find' as any});
Intl.Collator?.(locale, {usage: 'find' as any});
(Intl?.Collator)(locale, {usage: 'find' as any});
(Intl?.Collator)?.(locale, {usage: 'find' as any});
Intl?.Collator?.supportedLocalesOf?.(locale, {usage: 'find'} as any);
Intl?.Collator?.(locale, {usage: 'find' as any})?.compare('a', 'b');
Intl.NumberFormat.supportedLocalesOf(locale, {localeMatcher: 'best'  as any});
Intl.NumberFormat.supportedLocalesOf(locale, {style: 'percent'} as any);
Intl.Locale(locale, {language: 'x'});
globalThis.Intl.NumberFormat(locale, {style: 'money' as any});
new window.Intl.NumberFormat(locale, {style: 'money' as any});
const {NumberFormat} = Intl;
new NumberFormat(locale, {style: 'money' as any});

// Receivers.
amount.toLocaleString(locale, {style: 'money' as any});
bigAmount.toLocaleString(locale, {style: 'money' as any});
(1e3).toLocaleString(locale, {style: 'money' as any});
12n.toLocaleString(locale, {style: 'money' as any});
bytes.toLocaleString(locale, {style: 'money' as any});
Uint8Array.of(1).toLocaleString(locale, {style: 'money' as any});
mixed.toLocaleString(locale, {style: 'money' as any});
unknownValue.toLocaleString(locale, {style: 'money'});
[1].toLocaleString(locale, {style: 'money' as any});
text.localeCompare(text, locale, {sensitivity: 'bases' as any});
text.localeCompare(text, locale, {sensitivity: 'base'});
'a'.localeCompare('b', undefined, {numerics: true} as any);
`a${text}`.localeCompare('b', undefined, {usage: 'find' as any});
unknownValue.localeCompare('b', undefined, {usage: 'find'});
function compare(this: string, other: 'a' | 'b', wrapped: String, value: 1 | -2 | 3n): void {
	other.localeCompare('b', undefined, {usage: 'find' as any});
	wrapped.localeCompare('b', undefined, {usage: 'find' as any});
	value.toLocaleString(locale, {style: 'money' as any});
	this.localeCompare('b', undefined, {usage: 'find' as any});
}

// Not read.
new Intl.NumberFormat(locale, {...objectOptions, style: 'money' as any});
new Intl.NumberFormat(...[locale], {style: 'money' as any});
new Intl.NumberFormat(locale, objectOptions);
new Intl.NumberFormat(locale, {style: 'percent', ['style']: 'money' as any});
new Intl.NumberFormat(locale, {[dynamicOption]: 'money', style: 'money'} as any);
new Intl.NumberFormat(locale, {get style() { return 'money' as any; }});
new Intl.NumberFormat(locale, {style() {}} as any);
new Intl.NumberFormat(locale, {__proto__: objectOptions, style: 'money'} as any);
new Intl.NumberFormat(locale, {['__proto__']: objectOptions, style: 'percent'} as any);
new Intl.NumberFormat(locale);
new Intl.NumberFormat(locale, ({style: 'money'} as any)!);
{
	const Intl = {NumberFormat: class { constructor(..._: unknown[]) {} }};
	new Intl.NumberFormat(locale, {style: 'money'});
}
