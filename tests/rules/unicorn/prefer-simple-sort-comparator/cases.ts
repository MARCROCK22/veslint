export {};
interface Item { score: number; name: string; big: bigint; list: number[]; any: any }
declare const array: Item[];
declare const numbers: number[];
declare const strings: string[];
declare const mixed: (string | number)[];
declare const bigints: bigint[];
declare const bigintArray: BigInt64Array;
declare const typed: Float32Array;
declare const set: Set<number> & { sort(callback: unknown): void };
declare const anything: any;
declare const key: 'score';

numbers.sort((a, b) => a > b ? 1 : -1);
numbers.sort((a, b) => a < b ? 1 : -1);
numbers.sort((a, b) => a >= b ? 1 : -1);
numbers.sort((a, b) => b > a ? 1 : -1);
numbers.toSorted((a, b) => a > b ? 1 : a < b ? -1 : 0);
numbers.toSorted((a, b) => a < b ? -1 : b < a ? 1 : 0);
numbers.toSorted((a, b) => a > b ? 1 : (b > a ? -1 : +0));
numbers.sort((a, b) => a > b ? +2 : -0.5);
numbers.sort((a, b) => { return a > b ? 1 : -1; });
numbers.sort((a, b) => { if (a > b) return 1; return -1; });
numbers.sort((a, b) => { if (a > b) { return 1; } else { return -1; } });
numbers.sort((a, b) => { if (a > b) { return 1; } else if (a < b) { return -1; } else return 0; });
numbers.sort((a, b) => {
  if (a > b) {
    return 1;
  }

  if (a < b) {
    return -1;
  }

  return 0;
});
numbers.sort(function (a, b) { if (a < b) { return -1; } return a > b ? 1 : 0; });
numbers.sort(function compare(ñ, é) { return ñ > é ? 1 : -1; });
numbers.sort((a, b) => a > b ? 1 : /* é😀 */ -1);
numbers.sort((a, b) => a > b ? 1 : -1 /* é😀 */);
numbers.sort((a: number, b: number): number => a > b ? 1 : -1);
array.sort((a, b) => a.score > b.score ? 1 : -1);
array.sort((a, b) => a.name > b.name ? 1 : -1);
array.sort((a, b) => a.big > b.big ? 1 : -1);
array.sort((a, b) => a.any > b.any ? 1 : -1);
array.sort((a, b) => a.list[0] > b.list[0] ? 1 : -1);
array.sort((a, b) => a.list['length'] > b.list['length'] ? 1 : -1);
array.sort((a, b) => a[key] > b[key] ? -1 : 1);
strings.sort((a, b) => a > b ? 1 : -1);
mixed.sort((a, b) => a > b ? 1 : -1);
bigints.sort((a, b) => a > b ? 1 : -1);
bigintArray.sort((a, b) => a > b ? 1 : -1);
typed.sort((a, b) => a > b ? 1 : -1);
anything.sort((a, b) => a > b ? 1 : -1);
anything.sort((a, b) => a.x > b.x ? 1 : -1);
[1, 2].sort((a, b) => a > b ? 1 : -1);
['é', 2].sort((a, b) => a > b ? 1 : -1);
[1n, 2n].sort((a, b) => a > b ? 1 : -1);
[...anything, , 1].sort((a, b) => a > b ? 1 : -1);
const words = ['é', '😀'] as any;
words.sort((a, b) => a > b ? 1 : -1);
(words as any).sort((a, b) => a > b ? 1 : -1);
const digits = [1, 2];
digits!.sort((a, b) => a > b ? 1 : -1);
numbers?.sort((a, b) => a > b ? 1 : -1);
numbers.sort?.((a, b) => a > b ? 1 : -1);
numbers.sort(((a, b) => a > b ? 1 : -1));
numbers.sort((a, b) => a > b ? 1 : -1).sort((a, b) => a < b ? 1 : -1);

// Not reported.
numbers.sort((a, b) => a - b);
numbers.sort((a, b) => a > b ? 1 : 0);
numbers.sort((a, b) => a > b ? 0 : -1);
numbers.sort((a, b) => a > b ? 0 : a < b ? -1 : 1);
numbers.sort((a, b) => a > b ? 1 : a < b ? 1 : -1);
numbers.sort((a, b) => a === b ? 0 : a > b ? 1 : -1);
numbers.sort((a, b) => a > b ? b : -1);
numbers.sort((a, b) => a > 1 ? 1 : -1);
numbers.sort((a, b) => a > a ? 1 : -1);
numbers.sort((a, b) => 1);
numbers.sort((a) => a > 1 ? 1 : -1);
numbers.sort(async (a, b) => a > b ? 1 : -1);
numbers.sort(function* (a, b) { return a > b ? 1 : -1; });
numbers.sort((a, b) => { if (a > b) return 1; });
numbers.sort((a, b) => { if (a > b) return; return -1; });
numbers.sort((a, b) => { anything(); return a > b ? 1 : -1; });
numbers.sort((a, b = 1) => a > b ? 1 : -1);
numbers.sort((a, b) => (a > b ? 1 : -1) as number);
numbers.sort((a, b) => a! > b! ? 1 : -1);
numbers.sort(((a, b) => a > b ? 1 : -1) as any);
numbers.sort((a, b) => a > b ? 1 : -1, 1);
numbers['sort']((a, b) => a > b ? 1 : -1);
array.sort((a, b) => a.score > b.score ? 1 : a.name < b.name ? -1 : 0);
array.sort((a, b) => a.score > b['score'] ? 1 : -1);
array.sort((a, b) => a?.score > b?.score ? 1 : -1);
set.sort((a, b) => a > b ? 1 : -1);
'text'.sort((a, b) => a > b ? 1 : -1);
