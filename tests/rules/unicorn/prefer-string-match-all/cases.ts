declare function log(...all: unknown[]): void;
export function reported() {
  const text = 'ñ 😀 foo';
  const regexp = /o/g;
  let match;
  while ((match = regexp.exec(text)) !== null) {
    log(match);
  }
}
export function forms() {
  const text = 'foo';
  const one = /o/g, two = new RegExp('o', 'gi');
  let three = /o/gu;
  let a;
  while (a = one.exec(text)) log(a);
  let b: RegExpExecArray | null;
  while (null != (b = two.exec(text))) {
    log(b[0], b.index);
    if (b) continue;
    break;
  }
  let c;
  while ((c = three.exec(text)) != null);
  using resource = null;
  log(resource);
}
export function comments() {
  const text = 'foo';
  const regexp = /o/g;
  let match;
  // why
  while ((match = regexp.exec(text)) !== null) {
    log(match);
  }
}
export function inside() {
  const text = `foo`;
  const regexp = /o/g;
  /* before */ let match; while ((match = regexp.exec(text)) !== null) { /* in */ log(match); }
}
export function nested() {
  const text = 'foo';
  const regexp = /o/g;
  if (text) {
    let match;
    while ((match = regexp.exec(text))) log(match);
  }
}
export function patterns() {
  const text = 'foo';
  const empty = /o*/g, anchor = /^|a/g, once = /o/, class_ = /[\q{ab|c}d]/gv, class2 = /[a--b]c/gv, group = /(?:a|b*c)/g;
  const reference = /(a)\1/g, look = /(?=a)/g, optional = /(a?)+/g, from = new RegExp('a', 'g'), dynamic = new RegExp(text, 'g');
  let a; while ((a = empty.exec(text))) log(a);
  let b; while ((b = anchor.exec(text))) log(b);
  let c; while ((c = once.exec(text))) log(c);
  let d; while ((d = class_.exec(text))) log(d);
  let e; while ((e = class2.exec(text))) log(e);
  let f; while ((f = group.exec(text))) log(f);
  let g; while ((g = reference.exec(text))) log(g);
  let h; while ((h = look.exec(text))) log(h);
  let i; while ((i = optional.exec(text))) log(i);
  let j; while ((j = from.exec(text))) log(j);
  let k; while ((k = dynamic.exec(text))) log(k);
}
export function not(text: string) {
  const known = 'foo';
  const regexp = /o/g;
  var old = /o/g;
  const other = /o/g;
  const read = /o/g;
  let a; while ((a = regexp.exec(text))) log(a);
  let b; while ((b = old.exec(known))) log(b);
  let c = null; while ((c = regexp.exec(known))) log(c);
  let d, e; while ((d = regexp.exec(known))) log(d, e);
  let f; while ((f = other.exec(known))) { f = null; }
  let g; while ((g = read.exec(known))) { log(read.lastIndex); }
  let h; while ((h = /o/g.exec(known))) log(h);
  const closed = /o/g;
  let i; while ((i = closed.exec(known))) { log(() => i); }
  const kept = /o/g;
  let j; while ((j = kept.exec(known))) { log(j); }
  log(j);
  const typed = /o/g;
  let k; while ((k = typed.exec(known)) === null) { log(k); }
  let l; while ((l = typed.exec(known))) { class A { x = l; } log(A); }
}
export function outer() {
  const text = 'foo';
  const regexp = /o/g;
  for (const x of [1, 2]) {
    log(x);
    let match;
    while ((match = regexp.exec(text)) !== null) log(match);
  }
  const pair = { text: 'a' };
  const inner = /o/g;
  let match; while ((match = inner.exec(pair.text))) log(match);
}
export namespace Space {
  const text = 'foo';
  const regexp = /o/g;
  let match;
  while ((match = regexp.exec(text)) !== null) log(match);
}
export class Block {
  static {
    const text = 'foo';
    const regexp = /o/g;
    let match;
    while ((match = regexp.exec(text)) !== null) log(match);
  }
}
switch (1) {
  case 1:
    const text = 'foo';
    const regexp = /o/g;
    let match;
    while ((match = regexp.exec(text)) !== null) log(match);
}
const text2 = 'foo';
const regexp2 = /o/g;
let match2;
while ((match2 = regexp2.exec(text2)) !== null) log(match2);
