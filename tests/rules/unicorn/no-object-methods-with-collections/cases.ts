// unicorn/no-object-methods-with-collections: `Object.keys(map)` is an empty array.
declare const map: Map<string, number>;
declare const readonlyMap: ReadonlyMap<string, number>;
declare const set: Set<string>;
declare const either: Map<string, number> | ReadonlyMap<string, number>;
declare const mixed: Map<string, number> | Set<string>;
declare const maybe: Map<string, number> | undefined;
declare const plain: Record<string, number>;
declare const holder: { map: Map<string, number> };
declare const flag: boolean;
declare function getSet(): Set<string>;

const r1 = Object.keys(map);
const r2 = Object.values(set);
const r3 = Object.entries(readonlyMap);
const r4 = Object.keys(either);
const r5 = Object.keys(new Map());
const r6 = Object.keys(new Set(['é😀']));
const r7 = Object.keys(new Set);
const r8 = Object.keys(map as Map<string, number>);
const r9 = Object.keys(map!);
const r10 = Object.keys(<Map<string, number>>map);
const r11 = Object.keys((flag ? map : readonlyMap));
const r12 = Object.keys(flag ? map : readonlyMap);
const r13 = Object.keys(getSet());
const r14 = Object.keys(holder.map);
const r15 = Object.keys(/* map */ map);
const r16 = Object.keys((/* map */ map));
const r17 = Object.keys((map, set));
function f1() { return Object.keys(map); }
function f2() { return(Object.keys(map)); }
function* f3() { yield Object.values(set); }
const alias = map;
Object.keys(alias).length;
for (const x of Object.keys(alias)) { }

// Not reported.
const n1 = Object.keys(plain);
const n2 = Object.keys(mixed);
const n3 = Object.keys(maybe);
const n4 = Object.keys?.(map);
const n5 = Object?.keys(map);
const n6 = Object['keys'](map);
const n7 = Object.assign(map);
const n8 = Object.keys(new WeakMap());
class OwnMap extends Map<string, number> { }
const n9 = Object.keys(new OwnMap());
{
  const Object = { keys(x: unknown) { return x; } };
  Object.keys(map);
}
{
  class Map<T> { a!: T; }
  Object.keys(new Map<string>());
}
