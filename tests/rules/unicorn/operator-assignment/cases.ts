declare let a: any, b: any, ñ: any;
declare const box: any;
a = a + b;
a = b + a;
a = b * a;
box.x = box.x + 1;
box[b].x = box[b].x + 1;
a = `${a}b`;
a = `${a}${b}`;
a = `${a}${b}c${a}`;
a = `${a}`;
a = `a${a}b`;
a = `${b}a`;
a = `${a as string}b`;
a = `${(a)}b`;
a = `${ a }b`;
ñ = `${ñ}ñ 😀`;
box.x = `${box.x}b`;
a += `${a}b`;
(a) = (`${a}b`);
a = `${a /* gone */}b`;
a = /* gone */ `${a}b`;
a /* gone */ = `${a}b`;
a = `${a}${/* kept */ b}`;
a = `${
  a
}
b`;
a = `
${a}b`;
a = `\
${a}b`;
a = tag`${a}b`;
declare function tag(strings: TemplateStringsArray, ...all: unknown[]): string;
const inner = (a = `${a}b`);
const [first = (a = `${a}b`)] = [];
