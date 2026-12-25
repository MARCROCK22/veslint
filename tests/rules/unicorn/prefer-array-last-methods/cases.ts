declare const array: number[];
declare const typed: Uint8Array;
declare const maybe: number[] | undefined;
declare const set: Set<number> & { reverse(): number[] };
declare const anything: any;
declare function use(...values: unknown[]): void;

use(array.reverse().find(value => value > 1));
use(array.toReversed().find(value => value > 1));
use(array.reverse().findIndex(value => value > 1));
use(array.toReversed().indexOf(1));
use(array.reverse().reduce((sum, value) => sum + value, 0));
use([...array].reverse().find(value => value === 1));
use(array.slice().reverse()!.find(value => value === 1));
use((array.toReversed()).reduce((sum, value) => sum + value));
use((array).toReversed().find(value => value > 1, 'ñ😀'));
use(typed.toReversed().find(value => value > 1));
use(anything.reverse().find());
use(array.reverse()
  .find(value => value > 1));
use(array/* keep */.reverse().find(value => value > 1));
use(array.reverse(/* keep */).find(value => value > 1));
use((/* keep */ array).reverse().find(value => value > 1));
use(array.reverse()/* keep */.find(value => value > 1));
use(array.toReversed().find(value => value > 1)?.toString());
use(maybe?.reverse().find(value => value > 1));
use(array.reverse().toReversed().find(value => value > 1));

// Not reported.
use(array.reverse().findLast(value => value > 1));
use(array.reverse()?.find(value => value > 1));
use(array.reverse().find?.(value => value > 1));
use(array.reverse?.().find(value => value > 1));
use(array.reverse()['find'](value => value > 1));
use(array['reverse']().find(value => value > 1));
use((array as any).reverse(1).find((value: number) => value > 1));
use(set.reverse().find(value => value > 1));
use(new Set(array).reverse().find((value: number) => value > 1));
use(array.reverse().map(value => value).find(value => value > 1));
use(array.reverse());
