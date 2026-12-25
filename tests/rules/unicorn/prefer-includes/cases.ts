declare const values: string[];
declare const text: string;
declare const anything: any;
declare const patterns: RegExp[];
declare const value: string;
declare const _: { indexOf(...all: unknown[]): number };
declare function use(...all: unknown[]): void;
declare function read(...all: unknown[]): string;
const missing = NaN;

use(values.indexOf(value) !== -1, values.indexOf(value) != -1, values.indexOf(value) > -1);
use(values.indexOf(value) === -1, values.indexOf(value) == -1, values.indexOf(value) <= -1);
use(values.indexOf(value) >= 0, values.indexOf(value) < 0);
use(text.lastIndexOf('ñ 😀') !== -1, text.lastIndexOf('a') === -1);
use(values.indexOf(value, 0) !== -1, values.indexOf(value, 1) !== -1);
use((values as string[]).indexOf(value) !== -1, values!.indexOf(value) === -1);
use(typeof (values.indexOf(value) === -1), -(values.indexOf(value) === -1));
use((values.indexOf(value) === -1).toString());
use(patterns.indexOf(/x/) !== -1, [/x/].indexOf(/x/) !== -1);
use((read() || values).indexOf('a') === -1);
use(values.indexOf((read(), value)) !== -1, values.indexOf(...(['a'] as const)) !== -1);
use(values.some((x) => x === value));
use(values.some((x) => 'a' === x), values.some(function (x) { return x === value; }));
use(values.some((x) => x === read()), values.some((x) => value === x) ? 1 : 2);
use(text.indexOf('a') !== -1 ? 1 : 2);
if (values.some((x) => x === value)) use();
function f() {
  return(values.indexOf(read(/* keep */))) !== -1;
}
use(values./* keep */indexOf(value) !== -1);
use(values.indexOf(value) /* keep */ !== -1);
use(values.indexOf(value, (/* keep */ 0)) !== -1);
use(f)
values.indexOf(value) === -1

// Not reported.
use(text.indexOf('a') !== 1, text.indexOf('a') < -1, text.indexOf('a') > 0);
use(-1 !== text.indexOf('a'));
use(_.indexOf(values, value) !== -1);
use(text.indexOf(/x/ as never) !== -1, anything.indexOf(/x/) !== -1);
use(values.indexOf(NaN as never) !== -1, values.indexOf(missing as never) !== -1);
use(text.lastIndexOf('a', 2) !== -1, values.lastIndexOf(...(['a'] as const)) !== -1);
use(values.some((x) => x == value), values.some((x) => x === x), values.some((x, i) => x === value && i > 0));
use(values.some(read as never));
use(values?.indexOf(value) !== -1, values.indexOf?.(value) !== -1);
use(values['indexOf'](value) !== -1);
