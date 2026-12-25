declare const test: boolean, a: number, b: number;
declare const key: 'x' | 'y';
declare const box: { x: number; y: number; m(n: number): number; n(n: number): number };
declare const other: typeof box;
declare function call(n: number | string, m?: number): number;
declare function call2(n: number): number;
declare function rest(...all: number[]): number;
declare function generic<T>(value: T): T;
declare function overload(n: number): number;
declare function overload(n: string): string;
declare function tag(strings: TemplateStringsArray): number;
declare function assertNumber(value: unknown): asserts value is number;

const calls = test ? call(1) : call(2);
const callsUnicode = test ? call('ñ') : call('😀');
const callsTwo = test ? call(1, a) : call(1, b);
const callsTwoBoth = test ? call(1, a) : call(2, b);
const callees = test ? call(1) : call2(1);
const rests = test ? rest(1, 2) : rest(1, 3);
const spreads = test ? rest(...[1]) : rest(...[2]);
const generics = test ? generic('a') : generic('b');
const genericsTyped = test ? generic<string>('a') : generic<string>('b');
const overloads = test ? overload(1) : overload('a');
const methods = test ? box.m(1) : box.n(1);
const methodsArgument = test ? box.m(1) : box.m(2);
const members = test ? box.x : box.y;
const memberBase = test ? box.x : other.x;
const computed = test ? box['x'] : box['y'];
const optional = test ? box?.x : box?.y;
const news = test ? new Date(1) : new Date(2);
const newsOther = test ? new Map([[1, 2]]) : new Set([1]);
const binary = test ? a + 1 : a + 2;
const binaryLeft = test ? a * 2 : b * 2;
const binaryBoth = test ? a + 1 : b + 2;
const inside = test ? 'x' in box : 'y' in box;
const objects = test ? { x: 1, y: 2 } : { x: 1, y: 3 };
const objectsCall = test ? { x: call(1), y: 2 } : { x: call(1), y: 3 };
const objectsTwo = test ? { x: 1, y: 2 } : { x: 3, y: 4 };
const arrays = test ? [1, 2] : [1, 3];
const arraysLong = test ? [1, 2] : [1, 2, 3];
const comments = test ? call(/* keep */ 1) : call(2);
const commentsOutside = /* keep */ test ? call(1) : call(2) /* keep */;
const sequence = test ? call((1, a)) : call((1, b));
const nested = test ? call(test ? 1 : 3) : call(2);
const parenthesized = (test ? call(1) : call(2));
const effects = call(1) ? call2(call(1)) : call2(call(2));
const asserted = (test ? call(1) : call(2)) as number;
const typeofed = typeof (test ? box.x : box.y);
(test ? box.m : box.n)(1);
(test ? box.x : box.y) satisfies number;
delete (test ? box.x : box.y);
(test ? tag : call2);
test ? { a: 1, b: 1 } : { a: 1, b: 2 }
test ? 'x' in box : 'y' in box
const noSemicolon = a
test ? [1, 2] : [1, 3]
;(test ? [a] : [b])
test ? assertNumber(a) : assertNumber(b);
async function waits() {
  return test ? await call(1) : await call(2);
}
test
  ? call(
      1,
    )
  : call(
      2,
    );
