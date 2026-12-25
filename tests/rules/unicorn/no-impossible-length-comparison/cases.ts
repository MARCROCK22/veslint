declare const list: string[];
declare const text: string;
declare const map: Map<string, number>;
declare const shape: { length: number; width: number };
declare const size: { size: number };
declare const maybe: string[] | undefined;
declare const count: number;
const minus = -1;
const zero = 0;
let changing = -1;

export const right = [list.length < 0, list.length <= 0, list.length <= -1, list.length > -1, list.length > 0, list.length >= 0, list.length >= 1, list.length === -1, list.length == -1, list.length !== -1, list.length != -1, list.length === 0, list.length === 1.5, list.length !== 1.5, list.length < -1, list.length < 1];
export const left = [0 > list.length, 0 >= list.length, -1 >= list.length, -1 < list.length, 0 < list.length, 0 <= list.length, -1 === list.length, 1.5 != list.length, 1 <= list.length];
export const values = [list.length < minus, list.length < zero, list.length < changing, list.length < Number.NEGATIVE_INFINITY, list.length === NaN, list.length < 2 - 2, list.length === (-1 as number), list.length < -0, list.length < count, list.length < (0n as never), list.length < ('0' as never), list.length === 2 ** 60, list.length < Math.min(0, 1)];
export const receivers = [text.length < 0, map.size < 0, shape.length < 0, size.size < 0, maybe?.length! < 0, maybe!.length < 0, (list as string[]).length < 0, (list.length as number) < 0, list['length'] < 0, [1].length < 0, 'x'.length < 0, new Set([1]).size < 0, new Map().size === -1, ((x: number) => x).length < 0];
export const shapes = [shape.width && shape.length < 0, shape.width > 0 && shape.length < 0, 'width' in shape && shape.length < 0];
export const others = [list.length + 1 < 0, list.length in shape, list.length - 0 < 0, list.length < list.length, list.at(-1)!.length < 0];
export class Custom {
	length = -1;
	size = -1;
	read() {
		return [this.length < 0, this.size === -1, (this as Custom).length < 0];
	}
}
export class Derived extends Custom {
	override read() {
		return [super.length < 0, this.length < 0];
	}
}
declare const custom: Custom;
export const instances = [custom.length < 0, custom.size < 0, new Custom().length < 0];
changing++;
