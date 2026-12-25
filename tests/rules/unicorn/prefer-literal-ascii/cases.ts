// unicorn/prefer-literal-ascii: the characters instead of their escapes.
declare const name: string;
declare function tag(strings: TemplateStringsArray, ...values: unknown[]): string;
export const a1 = '\x41\u0042\u{43}\u{00000044}';
export const a2 = 'it\x27s \u0022';
export const a3 = "it\x27s \u0022";
export const a4 = '\x5C \u005c \u{5C}n';
export const a5 = '\0\x31';
export const a6 = '\0\x61';
export const a7 = '\\\x31';
export const a8 = '\\\\x41';
export const a9 = '\x20\x7e\x7F\x1f\xA0\u{1F984}';
export const b1 = `\x41 ${name}\u0042`;
export const b2 = `\x60 \x24{name} \x24`;
export const b3 = `a\x20
b \x20	\u0020
c\u{20}`;
export const b4 = `\x20 end`;
export const b5 = `\x5c\x60`;
export const c1 = tag`\x41 ${'\x41'}`;
export type D1 = '\x41' | `\x42` | `\x5C` | `\x43${string}\x5C`;
export const d2 = { '\x41': 1, ['\x42']: 2 };
export enum D3 { A = '\x41' }
export const e2 = /\x41/;
export const e3 = 'é\x41🦄\x42';
export function f() {
  '\x41';
  '\x42' as string;
  return '\x43';
}
'\x44';
