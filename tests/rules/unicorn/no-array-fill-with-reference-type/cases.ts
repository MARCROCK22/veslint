declare const flags: string;
declare const pattern: RegExp;
declare const args: [string, string];
declare const array: unknown[];
declare const canvas: CanvasRenderingContext2D;
declare const set: Set<unknown>;
declare const typed: Uint8Array;
export {};

// Reported.
new Array(3).fill([]);
new Array(3).fill({});
new Array(3).fill({} as object);
new Array(3).fill(({a: 1}));
new Array(3).fill(<object>{});
new Array(3).fill({}!);
new Array(3).fill({} satisfies object);
new Array(3).fill(new Map());
new Array(3).fill(new Date(), 0, 2);
new Array(3).fill(class {});
new Array(3).fill(class Named {});
new Array(3).fill(/a/g);
new Array(3).fill(/a/iy);
new Array(3).fill(new RegExp('a', 'g'));
new Array(3).fill(RegExp('a', 'y'));
new Array(3).fill(new RegExp(/a/g));
new Array(3).fill(new RegExp(/a/g, undefined));
new Array(3).fill(new RegExp(/a/, `${'g'}`));
new Array(3).fill(new RegExp(new RegExp(RegExp('a', 'gi'))));
const shared = {a: 1};
array.fill(shared);
const sharedArray = [1] as const;
array.fill(sharedArray as unknown);
const sharedRegExp = /b/g;
array.fill(sharedRegExp);
array.fill(new RegExp(sharedRegExp, void 0));
array.fill(new Proxy({}, {}));
array['fill']({});
Array.from({length: 3}).fill(/* comment */ [] /* comment */);
[1, 2].fill(new Number(3) as unknown as number);

// Not reported.
new Array(3).fill(0);
new Array(3).fill('😀');
new Array(3).fill(null);
new Array(3).fill(() => {});
new Array(3).fill(function () {});
new Array(3).fill(/a/);
new Array(3).fill(/a/iu);
new Array(3).fill(new RegExp('a'));
new Array(3).fill(RegExp('a', 'i'));
new Array(3).fill(new RegExp('a', flags));
new Array(3).fill(new RegExp(pattern));
new Array(3).fill(new RegExp(...args));
new Array(3).fill(new RegExp('a', ...args));
new Array(3).fill(new RegExp(/a/g, 'i'));
new Array(3).fill(new RegExp(/a/g, ''));
new Array(3).fill(Symbol('a'));
new Array(3).fill(array);
new Array(3)?.fill({});
new Array(3).fill?.({});
new Array(3).fill();
new Array(3).fill(...[{}]);
let changing = {a: 1};
array.fill(changing);
changing = {a: 2};
canvas.fill(new Path2D());
typed.fill(new Number(3) as number);
(set as unknown as {fill(value: unknown): void}).fill({});
const name = 'fill';
array[name]({});
const loop: RegExp = new RegExp(loop);
array.fill(loop);

function shadowed(RegExp: new (pattern: string, flags?: string) => object) {
	array.fill(new RegExp('a'));
	const {inner} = {inner: {}};
	array.fill(inner);
}

shadowed(RegExp);
