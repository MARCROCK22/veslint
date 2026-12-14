declare const text: string;
declare const anything: any;
const regex = /a(?<foo>b)(c)(?<bar>d)/;
// Reported.
let match: RegExpExecArray | null;
while ((match = regex.exec(text))) {
  console.log(match[1], match[2], match[3]);
}
const found = text.match(/a(?<foo>b)c/);
export const a1 = found?.[1];
export const a2 = found![1];
export const a3 = found ? found[1] : found;
export const a4 = /(?<foo>a)/.exec(text)?.[1];
const [, first, second] = text.match(/(?<foo>a)(b)/)!;
export { first, second };
const { 1: one } = /(?<foo>a)/.exec(text)!;
export { one };
for (const m of text.matchAll(/(?<foo>a)/g)) {
  console.log(m[1], m['1'], m [ 1 ], m.groups!.foo);
}
export const a5 = [...text.matchAll(/(?<foo>a)/g)].map((m) => m[1]);
const widened: string[] = /(?<foo>a)/.exec(text)!;
export const a6 = widened[1];
const asAny: any = /(?<foo>a)/.exec(text);
export const a7 = asAny[1];
export const a8 = /(?<foo>a)/d.exec(text)!.indices![1];
// Not reported.
export const b1 = found?.[0];
export const b2 = found?.groups?.foo;
export const b3 = /(a)/.exec(text)?.[1];
export const b4 = anything.match(/(?<foo>a)/)[1];
export const b5 = text.match(/(?<foo>a)/g)?.[1];
export const b6 = /(?<foo>a)/.exec(text)?.[2];
export const b7 = /(?<foo>a)/.exec(text)?.index;
