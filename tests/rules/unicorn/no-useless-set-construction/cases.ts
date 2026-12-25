// unicorn/no-useless-set-construction: a Set made only for a method of Set, or from what one gives.
declare const a: Set<number>;
declare const b: Set<number>;
declare const readonlySet: ReadonlySet<number>;
declare const map: Map<number, string>;
declare const numbers: number[];
declare const flag: boolean;
declare function getSet(): Set<number>;
declare function tag(strings: TemplateStringsArray): unknown;

const r1 = a.union(new Set(b));
const r2 = a.intersection(new Set(map.keys()));
const r3 = a.isSubsetOf(new Set(b.values()));
const r4 = new Set(a).union(b);
const r5 = new Set(a.keys()).isDisjointFrom(map);
const r6 = new Set(a.union(b));
const r7 = new Set(a.difference(b)).has(1);
const r8 = new Set(new Set(a).union(new Set(b)));
const r9 = a.union(new Set((flag ? a : b)));
const r10 = a.union(new Set(flag ? a : b));
const r11 = new Set(flag ? a : b).union(b);
const r12 = a.union(new Set(/* why */ b));
const r13 = a.union(new Set((/* why */ b)));
const r14 = new Set(readonlySet).symmetricDifference(b);
const r15 = a.union(new Set(a as Set<number>));
const r16 = new Set(a as Set<number>).union(b);
const r17 = a.union(new Set(a!));
const r18 = a.union(new Set(getSet()));
const r19 = new (new Set(a.union(b)) as any)();
const r20 = new (new Set(a.union(b)).constructor as any)();
const r21 = a.isSupersetOf(new Set(b)) ? 'é😀' : '';
function statements() {
  numbers
  new Set(a.union(b)).clear()
  numbers
  new Set((flag ? a : b)).union(b)
  numbers;
  new Set((flag ? a : b)).union(b)
  return new Set(a.union(b));
}
const arrow = () => new Set(a.union(b));
const nested = () => { new Set(a.union(b)); };

// Not reported.
const n1 = new Set<number>(a.union(b));
const n2 = new Set(a).add(1);
const n3 = a.union(new Set(numbers));
const n4 = a.union(new Set(map.values()) as any);
const n5 = new Set(a).union(getSet());
const n6 = a?.union(new Set(b));
const n7 = a.union(new Set(b) as Set<number>);
const n8 = (new Set(a) as Set<number>).union(b);
const n9 = a.union(new Set<number>(b));
const n10 = new Set(a);
{
  class Set<T> { constructor(values: Iterable<T>) { } union(other: Set<T>) { return other; } }
  a.union(new Set(b) as any);
  new Set(new Set([1]).union(new Set([1])) as any);
}
