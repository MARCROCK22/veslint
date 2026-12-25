/* Comments and Unicode: ñ 😀 */
export function a(x = { b: 1 }) {}
export function b(x = {}) {}
export function c(x: object = { b: 1 } as const, y = (/* ñ */ { c: 1 }), z = <object>{ d: 1 }, w = { e: 1 } satisfies object, v = { f: 1 }!) {}
export function d({ x } = { x: 1 }, [y] = [{ y: 1 }], { z = { w: 1 } } = {}) {}
export const e = ({ x }: { x: number } = { x: 1 }) => x, f = (名前 = { '😀': 1 }) => 名前;
export class G { constructor(public x = { a: 1 }, private readonly y: object = { b: 1 }) {} set z(value: object) {} method(x = { a: 1 }) {} static s = (x = { ...{} }) => x; }
export const h = { method(x = { a: 1 }) {}, set value(x: object) {} }, i = function (x = { a: 1 }) {};
let j: object; [j = { a: 1 }] = []; ({ j = { a: 1 } } = {} as any);
export function k(...[x = { a: 1 }]: object[]) {}
export { j };
