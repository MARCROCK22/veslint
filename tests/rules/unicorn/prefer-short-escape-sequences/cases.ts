// unicorn/prefer-short-escape-sequences: `\n` instead of `\u000A`.
declare const name: string;
declare function tag(strings: TemplateStringsArray, ...values: unknown[]): string;
export const a1 = '\u0008\u0009\u000A\u000B\u000C\u000D\u0000';
export const a2 = "\u000a\u000b\u000c\u000d";
export const a3 = '\u00001 \u0000a \u0000';
export const a4 = '\\u000A \\\u000A \\\\u000A';
export const a5 = '\x0A\u{A}\u0041\u0022\u0027\u002F\u005C';
export const a6 = 'é\u000A🦄\u0009';
export const b1 = `\u000A${name}\u0009`;
export const b2 = `
\u000D
\\\u000D`;
export const b3 = tag`\u000A${'\u000A'}`;
export const c1 = /\u000A/;
export type D1 = '\u000A' | `\u000A` | `\u000A${string}\u0000`;
export enum D2 { A = '\u000A', '\u0009' = 1 }
export const d3 = { '\u000A': 1, ["\u000A"]: 2 } as const;
'use \u0009';
