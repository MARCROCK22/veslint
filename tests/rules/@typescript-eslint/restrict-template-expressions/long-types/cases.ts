// Where the text of a long type is cut: TypeScript 6 counts its UTF-16 units, not its bytes, and keeps
// what a mapped or conditional type starts with.
type Big = { a: { b: { c: { d: { e: { f: { g: 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa' } } } } } } };
type Accents = { [K in keyof Big]: Big[K] } & { one: 'éééééééééééééééééééééééééééééééééééééééééééééééééé'; two: '日本語日本語日本語日本語日本語日本語日本語日本語日本語日本語' };
type Wide = Accents & { three: 1; four: 2; five: 3; six: 4; seven: 5; eight: 6; nine: 7; ten: 8; eleven: 9; twelve: 10 };
type Emoji = { '😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀': 1; b: '😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀'; c: { d: { e: 1 } }; f: 2; g: 3 };
declare const wide: Wide;
declare const emoji: Emoji;
declare const accents: ['éééééééééééééééééééééééééééééééééééééééééééééééééé', 'éééééééééééééééééééééééééééééééééééééééééééééééééé', { a: 1 }, { b: 2 }, { c: 3 }, { d: 4 }];
const spread = { ...wide, extra: wide, more: [wide, wide], deep: { deeper: { deepest: wide } } };
const text = `${wide} ${emoji} ${accents} ${spread}`;
type Cond<T> = T extends string ? { [K in keyof Big]: Big[K] } : T extends number ? { aaaaaaaaaaaaaaaaaaaaaaaaaaa: T; bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb: T; cccccccccccccccccccccccccccccc: T } : T extends boolean ? { ddddddddddddddddddddddddddddd: T; eeeeeeeeeeeeeeeeeeeeee: T } : never;
type Direct<T> = { [K in keyof T as K extends `aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa${string}` ? K : `bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb${string & K}`]: { value: T[K]; readonly other: T[K] } };
function generic<T>(value: Cond<T>, mapped: { [K in keyof T]: Cond<T[K]> }, both: { a: 'éééééééééééééééééééééééééééééééééééééééééééééééééé'; b: T extends string ? { aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa: 1 } : { bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb: T extends number ? 1 : 2 } }, direct: Direct<T>, inline: { a: { aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa: 1; bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb: 2 }; m: { readonly [K in keyof T]?: T[K] } }, conditional: { a: { aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa: 1; bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb: 2 }; m: T extends (infer U)[] ? U : never }) {
  return `${value} ${mapped} ${both} ${direct} ${inline} ${conditional} ${{ both, direct }}`;
}
class Long<Aaaaaaaaaaaaaaaaaaaaaaaaaaaaaa, Bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb> { a!: Aaaaaaaaaaaaaaaaaaaaaaaaaaaaaa; b!: Bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb; }
declare const instance: Long<Long<Long<'ñññññññññññññññññññññññ', 1>, Long<'ñññññññññññññññññññññññ', 2>>, Long<Long<'ñññññññññññññññññññññññ', 3>, 4>>;
declare const callback: (first: { aaaaaaaaaaaaaaaaaaaaaaaaaa: 'éééééééééééééééé' }, second: { bbbbbbbbbbbbbbbbbbbbbbbbbbbb: 'éééééééééé' }, third: { ccccccccccccccc: 1 }) => { dddddddddd: { eeeeeeeeeeee: 1 } };
void [text, generic, `${instance} ${callback}`];
