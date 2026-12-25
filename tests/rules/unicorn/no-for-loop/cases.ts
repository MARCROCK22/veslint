declare const array: number[];
declare const items: { a: number; b: number }[];
declare const classes: string[];
declare const maybe: number[] | undefined;
declare const text: string;
declare const nodes: HTMLCollectionOf<Element>;
declare const list: NodeListOf<Element>;
declare const typed: Uint8Array;
declare const anything: any;
declare const own: { length: number; [index: number]: number };
declare const withEntries: { length: number; [index: number]: number; entries(): IterableIterator<[number, number]> };
declare const badEntries: { length: number; [index: number]: number; entries(): number };
declare const union: number[] | string[];
declare const mixed: number[] | HTMLCollectionOf<Element>;
declare function use(...all: unknown[]): void;
type Alias = readonly number[];

for (let i = 0; i < array.length; i++) {
  const element = array[i];
  use('ñ 😀', element);
}
for (let i = 0; i < array.length; i += 1) {
  use(array[i]);
}
for (let i = 0; array.length > i; i = i + 1) {
  use(i, array[i]);
}
for (var i = 0; i < array.length; i = 1 + i) {
  use(array[i]);
}
for (let i = 0; i < array.length; ++i) {
  let element = array[i], other = 1;
  use(i, element, other);
}
for (let i = 0; i < array.length; i++) {
  const other = 1, element = array[i];
  use(element, other);
}
for (let i = 0; i < items.length; i++) {
  const { a, b } = items[i];
  use(a, b);
}
for (let i = 0; i < items.length; i++) {
  const { a, b } = items[i];
  use(a, b, i, items[i].a);
}
for (let i = 0; i < classes.length; i++) {
  use(classes[i], classes[i]);
}
for (let i = 0, length = array.length; i < length; i++) {
  use(array[i]);
}
for (let i = 0, length = array.length; i < length; i++) {
  use(array[i], length);
}
for (let i = 0, length = array.length; i < length; i++, length) {
  use(array[i]);
}
for (let i = 0; i < array.length; i++) {
  const element: number = array[i];
  use(element);
}
for (let i = 0; i < array.length; i++) {
  let element = array[i];
  element = 1;
  use(element);
}
for (let i = 0; i < array.length; i++) {
  let element = array[i];
  element = 1;
  use(element, array[i]);
}
for (let i = 0; i < array.length; i++) {
  if (i) {
    const element = array[i];
    use(element);
  }
}
for (let i = 0; i < array.length; i++) {
  const element = array[i];
  if (element) {
    const element = 1;
    use(element);
  }
}
for (let i = 0; i < array.length; (i++)) {
  use(array[i]);
}
for (let i = 0; i < array.length; i++ /* keep */) {
  use(array[i]);
}
for (let i = 0; i < array.length; i++) {
  use(array[/* keep */ i]);
}
for (let i = 0; i < array.length; i++) {
  const element = /* keep */ array[i];
  use(element);
}
for (let i = 0; i < array.length; i++) {
  use(array[i]!.toFixed(), array[i].toFixed());
}
for (let i = 0; i < text.length; i++) {
  use(text[i], i);
}
for (let i = 0; i < text.length; i++) {
  use(text[i]);
}
for (let i = 0; i < nodes.length; i++) {
  use(nodes[i], i);
}
for (let i = 0; i < list.length; i++) {
  use(list[i], i);
}
for (let i = 0; i < typed.length; i++) {
  use(typed[i], i);
}
for (let i = 0; i < anything.length; i++) {
  use(anything[i], i);
}
for (let i = 0; i < own.length; i++) {
  use(own[i], i);
}
for (let i = 0; i < withEntries.length; i++) {
  use(withEntries[i], i);
}
for (let i = 0; i < badEntries.length; i++) {
  use(badEntries[i], i);
}
for (let i = 0; i < union.length; i++) {
  use(union[i], i);
}
for (let i = 0; i < mixed.length; i++) {
  use(mixed[i], i);
}
for (let i = 0; i < maybe!.length; i++) {
  use(maybe![i]);
}
function generic<T extends unknown[], U extends { length: number }, V>(first: T, second: U & number[], third: Alias, ...rest: V[]) {
  for (let i = 0; i < first.length; i++) {
    use(first[i], i);
  }
  for (let i = 0; i < second.length; i++) {
    use(second[i], i);
  }
  for (let i = 0; i < third.length; i++) {
    use(third[i], i);
  }
  for (let i = 0; i < rest.length; i++) {
    use(() => rest[i], i);
  }
}
const collection = document.getElementsByTagName('a');
for (let i = 0; i < collection.length; i++) {
  use(collection[i], i);
}
const functions: (() => void)[] = [];
for (let i = 0; i < functions.length; i++) {
  functions[i]();
}
for (let i = 0; i < array.length; i++) {
  const element = array[i]
  ;[element].forEach(use);
}
for (var j = 0; j < array.length; j++) {
  var last = array[j];
  use(last);
}
use(last, generic);

// Not reported.
for (let i = 0; i <= array.length; i++) {
  use(array[i]);
}
for (let i = 1; i < array.length; i++) {
  use(array[i]);
}
for (let i = 0; i < array.length; i += 2) {
  use(array[i]);
}
for (let i = 0; i < array.length; i--) {
  use(array[i]);
}
for (let i = 0; i < array.length; i++) use(array[i]);
for (let i = 0; i < array.length; i++) {
  use(i);
}
for (let i = 0; i < array.length; i++) {
  use(array[i], array);
}
for (let i = 0; i < array.length; i++) {
  use(array[i], array[i + 1]);
}
for (let i = 0; i < array.length; i++) {
  array[i] = 1;
}
for (let i = 0; i < array.length; i++) {
  [array[i]] = [1];
  ({ a: array[i] } = { a: 1 });
  [...array[i]] = [1];
}
for (let i = 0; i < array.length; i++) {
  array[i]++;
  delete array[i];
}
for (let i = 0; i < array.length; i++) {
  use(array[i]);
  i++;
}
for (let i = 0, length = array.length; i < length; i++) {
  use(array[i]);
  length = 2;
}
const constant = 'text';
for (let i = 0; i < constant.length; i++) {
  use(constant[i]);
}
const count = 1 + 1;
for (let i = 0; i < (count as any).length; i++) {
  use((count as any)[i]);
}
for (let i = 0, k = 0; i < array.length; i++) {
  use(array[i], k);
}
for (;;) break;
