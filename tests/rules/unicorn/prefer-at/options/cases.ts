declare const array: number[];
declare const text: string;
declare const utils: { getLast(value: unknown): unknown };
declare function last(value: unknown): unknown;
declare const nodes: NodeListOf<HTMLElement>;
declare const index: number;
declare const maybe: number[] | undefined;
declare function use(...values: unknown[]): void;
const three = 3;
const object = { 0: 'a' };
const asserted = { 0: 'a' } as const;
const list = ['a'];

use(array[0]);
use(array[1]);
use(array[(1)]);
use(array[1 + 1]);
use(array[three]);
use(array[-1]);
use(array[1.5]);
use(array[1e3]);
use(array['0' as never]);
use(array[index]);
use(array[/* keep */ 0]);
use(maybe?.[0]);
use(object[0]);
use(asserted[0]);
use(({ 0: 1 })[0]);
use('ñ😀'[0]);
use((1 as any)[0]);
use(list[0]);
use(nodes[0]);
use((() => 1)[0 as never]);
use((class {})[0 as never]);
use(array[array.length - 1]);
array[0] = 1;
new (array as any)[0]();
new ((array as any)[0])();
function first() { return arguments[0]; }

use(text.charAt(0));
use(text.charAt(-1));
use(text.charAt(-0));
use(text.charAt('-1' as never));
use(text.charAt(null as never));
use(text.charAt(Symbol.iterator as never));
use(text.charAt([-1] as never));
use(text.charAt(index));
use(text.charAt(three));
use(text.charAt(-1n as never));
use(text.charAt(text.length - 1));

use(utils.getLast(array));
use(last(array));
use(last([1]));
use(last(function () {}));
class Child extends (Object as any) {
  last(value: unknown) { return value; }
  read() { return [this.last(array), super.last(array), first]; }
}
use(Child);
