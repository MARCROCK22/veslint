declare const text: string, width: number, other: string, any_: any, unknown_: unknown, union: string | number, list: string[], object: {text: string; pad(): string};
declare let changing: string;
const zero = '0', space = ' ', two = '00', computed = '0' + '', count = 5, array = ['x'], [first] = ['x'], {length: size} = 'abc', conditional = width ? 'a' : 'b';

export const start = ['0'.repeat(5 - text.length) + text, ' '.repeat(5 - text.length) + text, `0`.repeat(5 - text.length) + text, "0".repeat(0x5 - text.length) + text, '\t'.repeat(5 - text.length) + text];
export const end = [text + '0'.repeat(5 - text.length), text + ' '.repeat(5 - text.length), text + `-`.repeat(5 - text.length), text + ('0').repeat(5 - text.length), text + ('0'.repeat(5 - text.length))];
export const notFixed = ['0'.repeat(width - text.length) + text, zero.repeat(5 - text.length) + text, object.text + '0'.repeat(5 - object.text.length), '0'.repeat(count - text.length) + text, computed.repeat(5 - text.length) + text];
export const invalid = ['00'.repeat(5 - text.length) + text, two.repeat(5 - text.length) + text, ''.repeat(5 - text.length) + text, '😀'.repeat(5 - text.length) + text, '0'.repeat(5 - other.length) + text, '0'.repeat(text.length - 5) + text, '0'.repeat(5 + text.length) + text, '0'.repeat(5) + text, '0'.repeat(5 - text.length) - (text as any), other.repeat(5 - text.length) + text, `${'0'}`.repeat(5 - text.length) + text, '0'.repeat(5 - text['length']) + text, '0'?.repeat(5 - text.length) + text, '0'.repeat?.(5 - text.length) + text, '0'.repeat(5 - text?.length) + text, '0'['repeat'](5 - text.length) + text];
export const chained = ['0'.repeat(5 - text.length) + text + other, other + '0'.repeat(5 - text.length) + text, other + ('0'.repeat(5 - text.length) + text), text + '0'.repeat(5 - text.length) + other, ('0'.repeat(5 - text.length) + text).length, 'a' + text + '0'.repeat(5 - text.length)];
export const wrapped = [('0'.repeat(5 - (text).length) + (text)), '0'.repeat((5) - text.length) + (text), '0'.repeat(5 - text!.length) + text!, ('0' as string).repeat(5 - text.length) + text, '0'.repeat(5 - (text as string).length) + (text as string), '0'.repeat((5 - text.length)) + text];
export const comments = ['0'.repeat(5 - text.length) /* c */ + text, /* c */ '0'.repeat(5 - text.length) + text /* c */, '0'.repeat(/* c */ 5 - text.length) + text];
export const types = ['0'.repeat(5 - any_.length) + any_, '0'.repeat(5 - (unknown_ as any).length) + unknown_, '0'.repeat(5 - (union as string).length) + union, '0'.repeat(5 - list.length) + list, '0'.repeat(5 - array.length) + array, '0'.repeat(5 - first.length) + first, '0'.repeat(5 - changing.length) + changing, '0'.repeat(5 - zero.length) + zero, '0'.repeat(5 - conditional.length) + conditional];
export const objects = ['0'.repeat(5 - object.pad().length) + object.pad(), '0'.repeat(5 - list[0]!.length) + list[0]!, '0'.repeat(5 - (list[0]!).length) + list[0]!, '0'.repeat(5 - object['text'].length) + object.text, '0'.repeat(5 - this.length) + this];

export const sliceStart = [('0'.repeat(5) + text).slice(-5), (' '.repeat(5) + text).slice(-5), (`0`.repeat(5) + text).slice(-(5)), (zero.repeat(5) + text).slice(-5), ('0'.repeat(5) + (text)).slice(-5), ('0'.repeat(5.0) + text).slice(-5)];
export const sliceEnd = [(text + '0'.repeat(5)).slice(0, 5), (text + ' '.repeat(5)).slice(0, 5), (text + `0`.repeat(5)).slice(0, 5), (text + zero.repeat(5)).slice(0, 5), (text + '\n'.repeat(0x5)).slice(0.0, 5)];
export const sliceInvalid = [('0'.repeat(5) + text).slice(-4), ('0'.repeat(5) + text).slice(5), ('0'.repeat(width) + text).slice(-width), ('0'.repeat(5) + object.text).slice(-5), ('0'.repeat(5) + text).slice(-5, 5), (text + '0'.repeat(5)).slice(1, 5), (text + '0'.repeat(5)).slice(0, 4), (text + '0'.repeat(5)).slice(-5), ('0'.repeat(5) + text)?.slice(-5), ('0'.repeat(5) + text).slice(), ('00000' + text).slice(-5), ('0'.repeat(5) + text).substring(-5), ('0'.repeat(5) + list).slice(-5), ('0'.repeat(5) + text).slice(...[-5]), ('0'.repeat(5) + first).slice(-5), ('0'.repeat(5) + size).slice(-5)];
export const sliceComments = [('0'.repeat(5) + /* c */ text).slice(-5), /* c */ (text + '0'.repeat(5)).slice(0, 5), (text + '0'.repeat(5)).slice(0, 5 /* c */)];

export function values(parameter: string, untyped: any, optional?: string) {
	const inner = parameter, number = 5, boolean = !parameter, called = (0, parameter), sequence = (parameter, 'x'), template = `${parameter}`;
	let written = parameter;
	written = 'x';
	function callable() {}
	class Constructor {}
	return [
		'0'.repeat(5 - inner.length) + inner,
		'0'.repeat(5 - (number as any).length) + number,
		'0'.repeat(5 - (boolean as any).length) + boolean,
		'0'.repeat(5 - called.length) + called,
		'0'.repeat(5 - sequence.length) + sequence,
		'0'.repeat(5 - template.length) + template,
		'0'.repeat(5 - written.length) + written,
		'0'.repeat(5 - callable.length) + callable,
		'0'.repeat(5 - Constructor.length) + Constructor,
		'0'.repeat(5 - untyped.length) + untyped,
		'0'.repeat(5 - optional!.length) + optional,
		'0'.repeat(5 - (() => 1).length) + (() => 1),
		(void 0, '0').repeat(5 - parameter.length) + parameter,
		(parameter, '0').repeat(5 - parameter.length) + parameter,
		(parameter ? '0' : '0').repeat(5 - parameter.length) + parameter,
		(true ? '0' : 'x').repeat(5 - parameter.length) + parameter,
		(null ?? '0').repeat(5 - parameter.length) + parameter,
	];
}

export function parenthesized(parameter: string) {
	const string = ('x'), number = (5) as any, commented = (/* c */ 5) as any, array = ([1]) as any, bare = (5), nested = (((/* c */ 'x'))), callable = (() => 1), padding = ('0'), constant = (('x' as string)), member = (object.text, 5);
	return [
		'0'.repeat(5 - string.length) + string,
		'0'.repeat(5 - number.length) + number,
		'0'.repeat(5 - commented.length) + commented,
		'0'.repeat(5 - array.length) + array,
		'0'.repeat(5 - (bare as any).length) + bare,
		'0'.repeat(5 - nested.length) + nested,
		'0'.repeat(5 - callable.length) + callable,
		'0'.repeat(5 - constant.length) + constant,
		'0'.repeat(5 - (member as any).length) + member,
		padding.repeat(5 - parameter.length) + parameter,
		(padding.repeat(5) + parameter).slice(-5),
	];
}

export function semicolons(a: string) {
	let b = a
	;(`0`).repeat(5 - a.length) + a
	b = `0`.repeat(5 - a.length) + a
	return b
}
'0'.repeat(5 - text.length) + text
const last = 1
'0'.repeat(5 - text.length) + text
void [last, changing, two];
