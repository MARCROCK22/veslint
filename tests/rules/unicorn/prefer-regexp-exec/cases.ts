declare const text: string;
declare const maybe: string | undefined;
declare const unknown: unknown;
declare const pattern: RegExp;
declare const object: { text: string; match(pattern: RegExp): string };
declare function read(): string;
declare function log(value: unknown): void;

export const one = text.match(/a/);
export const two = text['match'](/a/);
export const three = text[`match`](/a/i)?.[0];
export const four = 'ñ 😀'.match(/😀/u);
export const five = read().match(/a/);
export const six = object.text.match(/(a)/)!.length;
export const seven = (text + 'b').match(/a/);
export const eight = maybe!.match(/a/);
export const nine = (maybe ?? '').match(/a/);
export const ten = text.match(new RegExp('a', 'i'));
export const eleven = text.match(RegExp('a'));
export const twelve = text.trim().match(/a/)?.at(0);
export const [thirteen] = text.match(/a/) ?? [];
export const fourteen = text["\u006datch"](/a/);
const known = /a/;
const copy = new RegExp(known) as RegExp;
const global = /a/g;
export const fifteen = [text.match(known), text.match(copy), text.match(global), text.match(new RegExp(known))];
export const sixteen = text.match(/a/ as RegExp | string);
export const seventeen = text.match((/* one */ /a/));
export const eighteen = text /* one */ .match(/* two */ /a/ /* three */);
export const nineteen = text.match(/a/, );
export const twenty = (log(text), text).match(/a/);

// Not reported.
export const others = [
  text.match(/a/g), text.match(pattern), text.match('a'), text.match(new RegExp(text)), text?.match(/a/), maybe?.match(/a/),
  object.match(/a/), text.matchAll(/a/g), text.match?.(/a/), text.match(new RegExp('(')), text.match(new RegExp('a', text)),
  !text.match(/a/), Boolean(text.match(/a/)), !!text.match(/a/),
  // @ts-ignore
  unknown.match(/a/), text.match(), text.match(/a/, 1), text.match(...[/a/]),
];
if (text.match(/a/) && text.match(/b/)) {
  log(text.match(/a/) || text);
}
while (text.match(/a/)) break;
export function generic<T extends string, U extends string | number>(t: T, u: U, list: string[]) {
  // @ts-ignore
  return [t.match(/a/), u.match(/a/), list[0]!.match(/a/), list.at(-1)?.match(/a/), list.map((item) => item.match(/a/))];
}
export function keywords() {
  if (one) return'a'.match(/a/);
  for (const letter of'a'.match(/a/) ?? []) log(letter);
  throw'a'.match(/a/);
}
export const divided = 6 / +'2'.match(/2/)![0];
export const cast = (<string>unknown).match(/a/);
export const never = text.match(/a/ as never);
export const lineStart = text
text.match(/a/);
/a/.exec(text)?.at(0)?.match(/a/);
