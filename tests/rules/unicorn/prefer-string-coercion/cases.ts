declare const n: number, big: bigint, s: string, u: number | string, nb: number | bigint, any_: any, unknown_: unknown;
declare const maybe: number | undefined, date: Date, list: number[], boxed: Number, never_: never, literal: 1 | 2, flag: boolean;
declare const branded: number & {readonly brand: 'a'}, custom: {toString(): string}, liar: {toString(): 'a'};
declare const narrow: number & {toString(): 'a'};
enum Level { low, high }
enum Name { a = 'a' }

export const plain = [n.toString(), big.toString(), s.toString(), u.toString(), nb.toString(), any_.toString(), literal.toString(), boxed.toString()];
export const others = [date.toString(), list.toString(), flag.toString(), never_, custom.toString(), liar.toString(), branded.toString(), narrow.toString()];
export const enums = [Level.low.toString(), Name.a.toString(), (Level.high as Level).toString()];
export const literals = [(1).toString(), 1..toString(), 1.5.toString(), 1n.toString(), (-1).toString(), (+s).toString(), (~n).toString(), NaN.toString(), Infinity.toString()];
export const math = [Math.PI.toString(), Math.max(1, 2).toString(), Date.now().toString(), Number(s).toString(), BigInt(1).toString(), parseInt(s, 10).toString(), Number.MAX_VALUE.toString()];
export const operations = [(n + 1).toString(), (n * 2).toString(), (n + s).toString(), (big ** 2n).toString(), (n, big).toString(), (flag ? 1 : 2).toString(), (n || 1).toString()];
export const members = [list.length.toString(), list[0].toString(), list[0]!.toString(), s.length.toString(), s.indexOf('a').toString(), list.at(0)?.toString(), maybe?.toString(), maybe!.toString()];
export const forms = [n['toString'](), n[`toString`](), n['to' + 'String'](), n.toString(10), n.toString(...[]), n.toLocaleString(), n?.toString(), n.toString?.(), n.toString, (n.toString)(), n.valueOf().toString()];
export const chained = [n.toString().padStart(2), n.toString().length, big.toString()[0], `${n.toString()}`, n.toString().toString()];
export const comments = [n /* c */ .toString(), n.toString(/* c */), (/* c */ n).toString(), (n /* c */).toString(), /* c */ n.toString() /* c */, n
	// c
	.toString()];
export const asserted = [(s as unknown as number).toString(), (n as number).toString(), (<number>n).toString(), (n satisfies number).toString(), (unknown_ as bigint).toString(), (n as unknown as string).toString()];

export function keywords() {
	for (const a of[n.toString()]) void a;
	if (s in{}) return(1).toString();
	const a = typeof(1).toString();
	const b = 'a'in(n as any).toString();
	switch (s) { case(1).toString(): break; }
	return(n).toString() + a + b;
}

export function shadowed(String: (value: unknown) => string) {
	return n.toString() + String(1);
}
{
	type String = 1;
	const a = n.toString() as unknown as String;
	void a;
}
{
	const String = 1;
	void [n.toString(), String];
}

export function generic<T extends number, U extends bigint, V, W extends string | number>(t: T, u: U, v: V & {}, w: W) {
	return [t.toString(), u.toString(), v.toString(), w.toString()];
}

export function narrowed(value: string | number) {
	if (typeof value === 'number') return value.toString();
	return value.toString();
}

/** @type {number} */ (n).toString();
/** Not a cast. */ n.toString();
(/** @type {number} */ (n)).toString();
(1).toString()
;[n.toString()]
