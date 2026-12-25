declare const flag: boolean;
declare const maybe: boolean | undefined;
declare const text: string;
declare const count: number;
declare const big: bigint;
declare const object: { value: boolean; text: string; count: number; deep: { enabled: boolean } };
declare const items: boolean[];
declare function getText(): string;
declare function getFlag(): boolean;
declare function values(): string[];
let index = 0;

export const names = [Boolean(flag), String(text), Number(count), BigInt(big)];
export const kept = [Boolean(maybe), String(count), Number(text), BigInt(count), String(), String(text, count), String(...[text])];
export const nested = [String(String(text)), String(text.toString()), String(text).toString(), Number(String(text).length)];
export const optional = [text?.toString(), text.toString?.(), text['toString'](), text.toString(2 as never)];
export const plus = [+count, +text, +count.valueOf(), +getText().length, + +count, +(count + 1), -(+count)];
export const concatenation = [text + '', '' + text, `${text}` + '', text + ``, count + '', '' + count, text + '' + '', ('' + text) + 'x'];
export const comments = [
	String(/* keep */ text),
	String((/* keep */ text)),
	Number(getText(/* keep */).length),
	+getText(/* keep */).length,
	('prefix' + /* keep */ getText()) + '',
	('prefix' + /* keep */ getText()).toString(),
	!!/* keep */flag,
	!!(/* keep */ flag),
];
export function inferred(value: unknown) {
	return Boolean(typeof value === 'string');
}
export function annotated(value: unknown): boolean {
	return Boolean(typeof value === 'string');
}
export const isString = (value: unknown) => !!(typeof value === 'string');
export const hasName = (value: { name: string } | { message: string }) => !!('name' in value);
export function afterGuard(value: string | number | boolean) {
	if (typeof value === 'boolean') {
		throw new Error();
	}
	return!!(typeof value !== 'number');
}
export function groupedReturn(value: string | number | boolean) {
	return(!!(typeof value !== 'number'));
}
export function commentedReturn(value: string | number | boolean) {
	return !!(/* keep */ typeof value !== 'number');
}
export function parameters(enabled: boolean, loose?: boolean, fallback = true) {
	const bare = !!enabled;
	const annotatedBare: boolean = !!enabled;
	const member: boolean = !!object.value;
	const memberBare = !!object.value;
	const list = [!!enabled, !!loose, !!fallback, !!object.value, !!object.deep.enabled];
	const record = { enabled: !!enabled, value: !!object.value };
	getFlagOf(!!enabled);
	if (!!enabled && !!loose) return !!enabled;
	return [bare, annotatedBare, member, memberBare, list, record];
}
declare function getFlagOf(value: boolean): void;
export const arrow = (enabled: boolean) => !!enabled;
export const filtered = items.filter((item) => { if (index) { return !!item; } return !!item; });
export const filteredShort = items.filter((item) => { return !!item; });
export const mapped = items.map((item) => { if (index) { return !!item; } return !!item; });
export const doubled = [!!!flag, !!!!flag, !(!flag), !(!flag as boolean), !!(flag as boolean), !!flag!];
export const selected = [!!(true ? flag : text), !!(null ?? flag), !!('' || flag), !!(1 && flag), !!(0 && text), !!(flag ? true : false)];
export const logical = [!!(flag || text), !!(maybe ?? true), !!(maybe || true), !!(maybe && true), !!(object?.value ?? false), !!(text && flag)];
export const sequence = [!!(index, flag), !!(index = 1, !text), !!((flag) => true)];
export function assignment(value: boolean) {
	value = !!(value = !text);
	return !!value;
}
export const calls = [!!getFlag(), !!Array.isArray(items), !!text.includes('a'), !!(() => !text)(), !!(async () => true)(), !!(() => { return true; })(), !!items.includes(true), !!isNaN(count)];
export async function awaiting(promise: Promise<boolean>, holder: { ready: Promise<boolean> }) {
	const values = [!!(await promise), !!(await holder.ready), !!(await getFlag()), !!(await !text)];
	return values;
}
const alias = !text;
const later = () => !!lateAlias;
const lateAlias = !text;
export const bindings = [!!alias, !!lateAlias, later];
export const operators = [!!(text === 'x'), !!(count > 1), !!('a' in object), !!(object instanceof Object), !!true, !!null, !!delete (object as { value?: boolean }).value];
export const regexp = [!!/a/.test(text), !!/a/.global, !!new Set([1]).has(1)];
export const members = [!!object.value, !!items[0], !!object['value'], !!(object as { value: boolean }).value, !!object!.value];
export function compact() {
	return+String(values()[/* keep */ index]).length;
}
export function contextual() {
	return Number(String(values()[/* keep */ 0]).length)as number;
}
export function thrown() {
	throw+String(text).length;
}
export const removed = [
	delete (Number(object.count as number)), delete (+(object.count as number)), delete (Boolean(object.value as boolean)),
	delete ((object.text as string) + ''), delete ((object.text as string).toString()),
];
export const typeofs = [typeof String(text), typeof(String(text)), void String(text)];
export const tests = !!flag ? 1 : 2;
/** @type {boolean} */
export const documented = !!(/** @type {boolean} */ (flag));
/** @returns {boolean} */
export const returnsDocumented = (enabled: boolean) => !!enabled;
let done = 1
done++
+count
String([1].length + '')
String((() => 'a')())
export const instances = [String(new Date().toISOString()), Number(Date.now()), String(Date()), Number([1].push(2)), Number(new Date().setTime(1))];
export { done };
