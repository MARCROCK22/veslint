// unicorn/prefer-escaped-irregular-whitespace: the escapes instead of the characters.
declare const name: string;
declare function tag(strings: TemplateStringsArray, ...values: unknown[]): string;
export const a1 = 'a bc d᠎e f​g';
export const a2 = "    　﻿";
export const a3 = 'a‌b	c d';
export const a4 = '\  \\  \\\ ';
export const a5 = 'a\ b\\ c';
export const a6 = 'é 🦄　ñ';
export const b1 = `a ${name}　b`;
export const b2 = `\ \ 
 `;
export const b3 = tag` ${' '}`;
export const c1 = /a b/;
export const c2 = /a b/u;
export const c4 = /\ /;
export type D1 = ' ' | ` ` | ` ${string}`;
export enum D2 { A = ' ', ' b' = 1 }
export const d3 = { ' ': 1 } as const; 
export const d4 = (' ' as string)!; // a comment
