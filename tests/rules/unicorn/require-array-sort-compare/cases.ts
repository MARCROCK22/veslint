export {};
declare const array: number[];
declare const numbers: Float64Array;
declare const strings: readonly string[];
declare const set: Set<number> & { sort(): void };
declare const maybe: number[] | undefined;
declare const either: number[] | Set<number>;
declare const anything: any;
declare const comparator: (a: number, b: number) => number;
interface Sortable { sort(): void }
declare const sortable: Sortable;
interface Rows extends Array<number> { extra: boolean }
declare const rows: Rows;

array.sort();
array.toSorted();
strings.toSorted();
array.sort(undefined);
array.sort((undefined));
array.sort(undefined,);
array.sort(/* é😀 */);
array.sort(/* é😀 */ undefined);
array.sort((/* é😀 */ undefined));
array.sort((undefined /* é😀 */));
array.sort( );
array
  .filter(value => value > 1) // é
  .sort(
  );
array?.sort();
maybe?.toSorted();
maybe!.sort();
anything.sort();
unknown.sort();
rows.sort();
array.sort().toSorted().sort(undefined);
[3, 1, 2].sort();
[...set].sort();
Object.keys({ é: 1 }).sort();
Array.from(set).toSorted();
'a,b'.split(',').sort();
(array as number[]).sort();
array.sort<number>();
array.slice().sort()[0];
new (array.sort())();
if (array.sort()) anything();

// Not reported.
array.sort(comparator);
array.sort((a, b) => a - b);
array.sort(undefined!);
array.sort(void 0);
array.sort(null);
array.sort(undefined, 1);
array.sort(...[]);
array.sort?.();
array['sort']();
array[sort]();
numbers.sort();
numbers.toSorted();
set.sort();
either.sort();
sortable.sort();
new Set().sort();
'text'.sort();
({ sort() {} }).sort();
array.reverse();
