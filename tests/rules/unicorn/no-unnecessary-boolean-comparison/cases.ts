declare const values: Set<string>;
declare const flag: boolean;
declare const maybe: boolean | undefined;
declare const text: string;
declare const object: { value: boolean; list?: { enabled: boolean } };
declare function read(): boolean;
declare function fetchFlag(): Promise<boolean>;

export const membership = [values.has('a') === true, values.has('b') === false, values.delete('c') === false];
export const literalFirst = [true === flag, false === flag, true !== flag, false !== flag];
export const both = [true === true, false !== true];
export const loose = [flag == true, flag != false];
export const nullable = [maybe === true, maybe !== false, object.list?.enabled === true];
export const negated = [(text === 'x') === false, (flag && read()) === false, !flag === false, !flag !== false];
export const typed = [(flag as boolean) === true, flag! === false, (<boolean>flag) !== true];
export const comments = [
	flag /* keep */ === true,
	flag === /* keep */ true,
	(/* keep */ flag) === true,
	(/* keep */ flag) === false,
	(flag /* keep */) !== true,
];
export function compact() {
	return(flag) === true;
}
export function compactNegated() {
	return(flag)===false;
}
export const typeofFlag = typeof(flag) === 'boolean' === true;
export const grouped = [(flag === true) === true, ((flag) === true) !== true];
export const conditional = (flag ? read() : text === 'y') === true ? 1 : 2;
export const removed = delete ((object.value as boolean) === true);
export const removedNegated = delete ((object.value as boolean) === false);
export function* generate(): Generator<number, void, boolean> {
	const a = ((yield 1) === true) === true;
	const b = (function* () { yield 1; } && flag) === true;
	const c = !(yield 2) === true;
	if (a || b || c) yield 3;
}
export async function wait() {
	if ((await fetchFlag()) === true) return 1;
	if (await fetchFlag() === false) return 2;
	return 3;
}
let state = 0
state++
(flag === true) === false
state++
;[1].includes(1) === true
read() === true
export const inArrow = () => ({}).hasOwnProperty('a') === true;
export const assigned = (object.value = flag) === true;
export const run = (callback = (() => 'text') as unknown as () => boolean) => callback() === true;
export const parameter = ({ bar = false }: { bar?: boolean }) => bar === false;
export const mixed = ({ bar = false }: { bar?: boolean | 'baz' }) => bar === false;
if (flag === true) state++;
while (flag !== false) state--;
export { state };
