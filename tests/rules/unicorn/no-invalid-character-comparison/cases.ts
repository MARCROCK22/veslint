declare const text: string, any_: any, unknown_: unknown, union: string | string[], list: string[], bytes: Uint8Array, custom: {charAt(index: number): string; at(index: number): string}, index: number, maybe: string | undefined, literal: 'abc', template: `a${string}`;
const constant = 'abc', long = 'ab', initial = text;

export const calls = [text.charAt(0) === 'ab', text.charAt(0) !== 'ab', text.charAt(0) == 'ab', text.charAt(0) != 'ab', text.at(0) === 'ab', text.at(-1) !== 'ab', text.charAt() === 'ab', text.charAt(index) === `ab`, text.charAt(0, 1) === 'ab', text.at(...[0]) === 'ab'];
export const reversed = ['ab' === text.charAt(0), 'ab' !== text.at(0), `ab` == text[0], 'ab' != text[0]];
export const operators = [text.charAt(0) > 'ab', text.charAt(0) >= 'ab', text.charAt(0) + 'ab', 'ab' in {}, text.charAt(0) || 'ab'];
export const strings = [text.charAt(0) === 'a', text.charAt(0) === '', text.charAt(0) === '😀', text.charAt(0) === '\n', text.charAt(0) === '\u{1F600}', text.charAt(0) === 'é', text.charAt(0) === 'e\u0301', text.charAt(0) === '{{result}}', text.charAt(0) === 'a\nb', text.charAt(0) === long, text.charAt(0) === text, text.charAt(0) === 'a' + 'b', text.charAt(0) === `a${text}`, text.charAt(0) === (12 as any)];
export const members = [text[0] === 'ab', text[index] === 'ab', text['0'] === 'ab', text['12'] === 'ab', text['01'] === 'ab', text['-1' as any] === 'ab', text['1.0' as any] === 'ab', text['length'] === ('ab' as any), text['' as any] === 'ab', text[`0`] === 'ab', text['9007199254740991' as any] === 'ab', text['9007199254740992' as any] === 'ab', text['99999999999999999999' as any] === 'ab', text[1.5] === 'ab', text[-1] === 'ab', text[0x1] === 'ab', text[1n as any] === 'ab', text['1e3' as any] === 'ab', text[' 1' as any] === 'ab'];
export const optional = [text?.charAt(0) === 'ab', text.charAt?.(0) === 'ab', text?.[0] === 'ab', maybe?.at(0) === 'ab', maybe?.[0] === 'ab', maybe!.at(0) === 'ab', maybe![0] === 'ab', maybe!?.[0] === 'ab'];
export const receivers = [any_.charAt(0) === 'ab', any_[0] === 'ab', (unknown_ as string).charAt(0) === 'ab', union.at(0) === 'ab', union[0] === 'ab', list.at(0) === 'ab', list[0] === 'ab', list[0]![0] === 'ab', bytes.at(0) === ('ab' as any), custom.charAt(0) === 'ab', custom.at(0) === 'ab', literal[0] === ('ab' as any), template[0] === 'ab', constant[0] === ('ab' as any), initial.charAt(0) === 'ab', 'abc'.charAt(0) === 'ab', `${text}`[0] === 'ab', (text + '')[0] === 'ab', String(any_)[0] === 'ab', text.trim().charAt(0) === 'ab', text.split('')[0] === 'ab', list.join('')[0] === 'ab'];
export const wrapped = [(text.charAt(0)) === ('ab'), text.charAt(0)! === 'ab', (text.charAt(0) as string) === ('ab' as string), <string>text[0] === <string>'ab', (text[0] satisfies string | undefined) === ('ab' satisfies string), (text as string)[0 as number] === 'ab'];
export const both = ['ab'[0] === 'cd', 'ab' === 'cd', 'ab'.charAt(0) === 'cd'.charAt(0)];
export const other = [text.charCodeAt(0) === ('ab' as any), text.slice(0, 1) === 'ab', text['charAt'](0) === 'ab', text.charAt === ('ab' as any)];
export const nested = [text.charAt(0) === 'ab' || text.charAt(0) === 'cd', !(text[0] === 'ab'), (text[0] === 'ab') === false];
export function parameter(value: string, untyped, {destructured}: {destructured: string}) {
	if (value[0] === '//' || untyped[0] === '//') return destructured.charAt(0) !== '//';
	return (function <T extends string>(generic: T) { return generic[0] === 'ab'; })(value);
}
