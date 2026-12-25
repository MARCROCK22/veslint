declare const length: number;
declare const options: { size: number };
declare const text: string;
declare const anything: any;
declare const count: number | undefined;
declare function use(...values: unknown[]): void;
declare class Factory { constructor(...values: unknown[]); }
const size = 3;
const negative = -1;
const mutable = { size: 1 };

use([...Array(5).keys()]);
use([...new Array(length).keys()]);
use([...Array(options.size).keys()]);
use([...Array((length)).keys()]);
use([...Array((length, 2)).keys()]);
use([...Array(size).keys()]);
use([...(Array(length) as number[]).keys()]);
use([...Array(length)!.keys()]);
use([...(Array(length).keys())]);
use(Array.from(Array(5).keys()));
use(Array.from(new Array(length).keys()));
use(Array.from(new Array<number>(options.size).keys()));
use(Array.from<number>(Array(5).keys()));
use([...Array(anything).keys()]);
use([...Array(count!).keys()]);
use([...Array(count as number).keys()]);
use([...Array('ñ😀'.length).keys()]);
use(new Factory([...Array(length).keys()]));
new Array.from(Array(length).keys());
new (Array.from(Array(length).keys()) as never)();
use([/* keep */ ...Array(length).keys()]);
use([...Array(/* keep */ length).keys()]);
use([...Array(length /* keep */ + 1).keys()]);
use([...Array(length).keys(), ]);
use(typeof[...Array(length).keys()]);
for (const index of[...Array(length).keys()]) use(index);
function returned() { return[...Array(length).keys()]; }

// Not reported.
use([...Array(length).keys(), 1]);
use([1, ...Array(length).keys()]);
use([...Array(length, 2).keys()]);
use([...Array(length).values()]);
use([...Array(length).keys(1 as never)]);
use([...Array(length)?.keys()]);
use([...Array(negative).keys()]);
use([...Array(-1).keys()]);
use([...Array(1.5).keys()]);
use([...Array('5' as never).keys()]);
use([...Array(text as never).keys()]);
use([...Array(mutable.size).keys()]);
use([...Array(count).keys()]);
use([...Array.from({ length }).keys()]);
use([, ...Array(length).keys()]);
use([]);
use([,]);
use(Array.from(Array(length).keys(), value => value));
use(Array.from([1, 2].keys()));
use(Array.from?.(Array(length).keys()));
{
  const Array = Factory as any;
  use([...Array(length).keys()], Array.from(Array(length).keys()));
}
use(returned, text);
