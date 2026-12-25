// unicorn/prefer-set-methods: Set operations written with arrays.
declare const a: Set<number>;
declare const b: Set<number>;
declare const readonlySet: ReadonlySet<number>;
declare const holder: { a: Set<number> };
declare const array: number[];
declare const flag: boolean;
declare function getSet(): Set<number>;

// Unions.
const u1 = new Set([...a, ...b]);
const u2 = new Set([...a, ...b, ...readonlySet]);
const u3 = new Set<number | string>([...a, ...b]);
const u4 = new Set([...(flag ? a : b), ...b]);
const u5 = new Set([...a, /* and */ ...b]);
const u6 = new Set([...new Set<number>(), ...a]);
const u7 = new Set([...a as Set<number>, ...(b as Set<number>)]);
const u8 = new Set([...a!, ...b]).size;
const u9 = new (new Set([...a, ...b]).constructor as any)();
const u10 = new (new Set([...a, ...b]) as any);
function unions() {
  array
  new Set([...(a), ...b])
  array
  new Set([...a, ...b])
  return new Set([...a, ...b]);
}

// Intersections and differences.
const o1 = new Set([...a].filter(x => b.has(x)));
const o2 = new Set([...a].filter(x => !b.has(x)));
const o3 = [...a].filter(x => b.has(x));
const o4 = [...a].filter((x: number) => !b.has(x));
const o5 = new Set([...a].filter(x => (b as Set<number>).has(x)) as number[]);
const o6 = new Set([...a].filter(x => (flag ? a : b).has(x)));
const o7 = new Set([...a].filter(x => /* é😀 */ b.has(x)));
const o8 = new Set([...a].filter(x => b.has(x!)));
const o9 = [...a].filter(x => b.has(x)) as number[];
const o10 = [...holder.a].filter(x => b.has(x));
for (const x of[...a].filter(y => b.has(y))) { }
function operations() {
  array
  ;[...a].filter(x => b.has(x))
  return[...a].filter(x => !b.has(x));
}

// Predicates.
const p1 = [...a].every(x => b.has(x));
const p2 = [...a].every(x => !b.has(x));
const p3 = [...a].some(x => b.has(x));
const p4 = [...a].some(x => !b.has(x));
const p5 = ![...a].some(x => b.has(x));
const p6 = [...a].some(x => b.has(x)).toString();
const p7 = ([...a].some(x => b.has(x)) as any) ** 2;
const p8 = typeof[...a].some(x => b.has(x));
const p9 = [.../* a */ a].every(x => b.has(x));

// Sizes.
const s1 = a.intersection(b).size === 0;
const s2 = a.intersection(b).size !== 0;
const s3 = a.intersection(b).size > 0;
const s4 = 0 < a.difference(b).size;
const s5 = 0 === a.difference(b).size;
const s6 = (a.difference(b).size !== 0).toString();
const s7 = (flag ? a : b).intersection((b)).size === 0;
const s8 = a.intersection(b)./* é */size === 0;
if (a.intersection(b).size > 0) { }

// Not reported.
const n1 = new Set([...a, 1]);
const n2 = new Set([...a, ...array]);
const n3 = new Set([...a, ...getSet()]);
const n4 = new Set([...a, ...holder.a]);
const n5 = [...a].filter(x => b.has(x)).length;
const n6 = String([...a].filter(x => b.has(x)));
const n7 = [...a].filter((x, i) => b.has(x));
const n8 = [...a].filter(x => b.has(x) && b.has(x));
const n9 = [...a].filter(function (x) { return b.has(x); });
const n10 = [...a].filter(async x => b.has(x));
const n11 = [...a].filter(x => array.includes(x));
const n12 = [...a].filter(x => getSet().has(x));
const n13 = a.intersection(b).size === 1;
const n14 = a.intersection(b).size >= 0;
const n15 = a.intersection(b).size == 0;
const n16 = a.union(b).size === 0;
const n17 = [...a]?.filter(x => b.has(x));
const n18 = new Set([...a]);
const n19 = 0 > a.difference(b).size;
