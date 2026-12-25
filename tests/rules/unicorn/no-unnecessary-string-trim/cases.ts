import {z, z as zz, type z as typed, string} from 'zod';
import type {z as onlyType} from 'zod';
import * as namespace from 'zod';
import zod from 'zod';
import {'z' as quoted} from 'zod';
import {z as fake} from './zod';
import equals = require('zod');
declare const text: string, any_: any, unknown_: unknown, union: string | number, custom: {trim(): string}, list: string[], maybe: string | undefined;
const search = 'a', padded = ' a', trailing = 'a ', spaces = '  ', number = 1, object = {trim: () => 'a'}, array = ['a'] as any, asserted = 'a' as unknown as {trim(): string}, regexp = /a/ as any;
let changing = 'a';
changing = 'b';

export const start = [text.trim().startsWith('a'), text.trim().startsWith('a '), text.trim().startsWith(' a'), text.trim().startsWith(''), text.trim().startsWith(' '), text.trim().startsWith(`a`), text.trim().startsWith('a\u00A0'), text.trim().startsWith('a\uFEFF'), text.trim().startsWith('a\u200B'), text.trim().startsWith('a b')];
export const end = [text.trim().endsWith('a'), text.trim().endsWith('a '), text.trim().endsWith(' a'), text.trim().endsWith(''), text.trim().endsWith('\n'), text.trim().endsWith(`a\n`), text.trim().endsWith('\u2028a'), text.trim().endsWith('a b')];
export const constants = [text.trim().startsWith(search), text.trim().startsWith(padded), text.trim().endsWith(padded), text.trim().startsWith(trailing), text.trim().endsWith(trailing), text.trim().startsWith(spaces), text.trim().startsWith(changing), text.trim().startsWith(number as any)];
export const values = [text.trim().startsWith(1 as any), text.trim().startsWith(null as any), text.trim().startsWith(undefined as any), text.trim().endsWith(true as any), text.trim().endsWith(1n as any), text.trim().endsWith(/a/ as any), text.trim().endsWith([] as any), text.trim().endsWith({} as any), text.trim().endsWith(Symbol.iterator as any), text.trim().endsWith(NaN as any), text.trim().endsWith(-0 as any), text.trim().endsWith(void 0 as any)];
export const calls = [text.trim().startsWith(), text.trim().endsWith(), text.trim().startsWith('a', 1), text.trim().startsWith(...['a']), text.trim().startsWith(text), text.trim().startsWith('a' + 'b'), text.trim().startsWith('a' + text), text.trim().startsWith(text.trim()), text.trim().startsWith((text, 'a'))];
export const forms = [text.trim?.().startsWith('a'), text?.trim().startsWith('a'), text.trim()?.startsWith('a'), text.trim().startsWith?.('a'), text['trim']().startsWith('a'), text.trim()['startsWith']('a'), text.trim(1 as never).startsWith('a'), text.trimStart().startsWith('a'), text.trim().includes('a'), (text.trim()).startsWith('a'), (text.trim() as string).startsWith('a'), text.trim()!.startsWith('a'), (text).trim().startsWith('a')];
export const receivers = [any_.trim().startsWith('a'), (unknown_ as any).trim().startsWith('a'), (union as string).trim().startsWith('a'), custom.trim().startsWith('a'), object.trim().startsWith('a'), array.trim().startsWith('a'), asserted.trim().startsWith('a'), regexp.trim().startsWith('a'), list[0]!.trim().startsWith('a'), list.join().trim().startsWith('a'), maybe!.trim().startsWith('a'), maybe?.trim().endsWith('a'), ' a '.trim().startsWith('a'), `${text}`.trim().startsWith('a'), changing.trim().startsWith('a')];
export const literals = [({trim: () => 'a'}).trim().startsWith('a'), ([] as any).trim().startsWith('a'), (class { static trim() { return 'a'; } }).trim().startsWith('a'), ((() => 1) as any).trim().startsWith('a'), (function () {} as any).trim().startsWith('a'), (1 as any).trim().startsWith('a'), (null as any).trim().startsWith('a')];
export const schemas: any[] = [(z as any).string().trim().startsWith('a'), z.string().trim().startsWith('a'), zz.string().trim().endsWith('a'), typed.string().trim().startsWith('a'), onlyType.string().trim().startsWith('a'), namespace.string().trim().startsWith('a'), zod.string().trim().startsWith('a'), quoted.string().trim().startsWith('a'), fake.string().trim().startsWith('a'), equals.string().trim().startsWith('a'), string().trim().startsWith('a'), z.string(1).trim().startsWith('a'), z.string()!.trim().startsWith('a'), (z.string() as any).trim().startsWith('a'), z.number().trim().startsWith('a'), z?.string().trim().startsWith('a'), z['string']().trim().startsWith('a'), namespace.z.string().trim().startsWith('a')];
export const comments = [text /* c */ . /* c */ trim /* c */ ().startsWith('a'), text
	// c
	.trim()
	.endsWith('a')];
export function shadowed(z: any) {
	return z.string().trim().startsWith('a');
}
