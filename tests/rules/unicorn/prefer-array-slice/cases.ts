declare const array: number[];
declare const maybe: number[] | undefined;
declare const mixed: number[] | Set<number>;
declare const set: Set<number> & { splice(start: number): number[] };
declare const typed: Uint8Array & { splice(start: number): number[] };
declare const anything: any;
declare const start: number;
declare function use(...values: unknown[]): void;
class List extends Array<number> {
  last() { return this.splice(-1)[0]; }
  parent() { return super.splice(-1)[0]; }
}
class Custom {
  splice(index: number) { return [index]; }
  last() { return this.splice(-1)[0]; }
}

use(array.splice(-1)[0]);
use(array.splice(start)[start]);
use(array.splice(-1)['ñ' as never]);
use(array.splice(-1).at(0));
use(array.splice(-1)[0]!.toFixed());
use(array.splice(/* keep */ -1)[0]);
use([1, 2].splice(-1)[0]);
use(maybe?.splice(-1)[0]);
use(maybe!.splice(-1)[0]);
use(anything.splice(-1)[0]);
use(new List().splice(-1).at(0));
use(mixed.splice(-1)[0]);
use(array.splice(-1)[0]?.toFixed(), '😀');

// Not reported.
use(array.splice(-1));
use(array.splice(-1, 1)[0]);
use(array.splice(...[1] as [number])[0]);
use(array.splice(-1)?.[0]);
use(array.splice(-1)?.at(0));
use(array.splice(-1).at?.(0));
use(array.splice(-1).at());
use(array.splice(-1).at);
use(array.splice(-1).length);
use(array['splice'](-1)[0]);
use(array.splice?.(-1)[0]);
use((array.splice(-1) as number[])[0]);
use(array.splice(-1)!.at(0));
array.splice(-1)[0] = 1;
array.splice(-1)[0]!++;
delete array.splice(-1)[0];
[array.splice(-1)[0]] = [1];
use(set.splice(-1)[0]);
use(typed.splice(-1)[0]);
use(new Custom().splice(-1)[0]);
use('text'.splice(-1)[0]);
