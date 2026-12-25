// unicorn/no-mismatched-map-key: `map.has(a)` before `map.get(b)`.
declare let map: Map<any, any>;
declare let other: Map<any, any>;
declare const holder: { map: Map<any, any>; key: string; other: string };
declare const a: string;
declare const b: string;
declare function use(...values: unknown[]): void;
declare function key(): string;

if (map.has(a)) { map.get(b); }
if (map.has(a)) use(map.get(b));
if (!map.has(a)) { map.set(b, 1); }
if (!map.has(a)) { } else { map.get(b); }
if (b && map.has(a)) { map.get(b); }
if (map.has('é😀')) { map.get('é'); }
if (map.has(1)) { map.get(`1`); }
if (map.has(NaN)) { map.get(0); }
if (holder.map.has(holder.key)) { holder.map.get(holder.other); }
if (map!.has(a)) { map.get(b as string); }
if ((map as Map<string, string>).has(a)) { (map).get((b)); }
if (map.has(a as any)) { map.get(b!) as number; }
while (map.has(a)) { map.get(b); }
const c1 = map.has(a) ? map.get(b) : map.get(b);
const c2 = map.has(a) && map.get(b);
const c3 = map.has(a) || map.set(b, 1);
const c4 = !map.has(a) && map.set(b, 1);
const c5 = map.has(a) ? [map.get(b), map.get(b)] : undefined;
if (map.has(a)) { if (map.has(b)) { map.get(b); } }
if (map.has(a)) { if (other.has(b)) { map.get(b); } }
if (map.has(a)) { other.get(b); } else if (b) { map.get(b); }
class Store {
  map = new Map<string, number>();
  read(first: string, second: string) {
    if (this.map.has(first)) { return this.map.get(second); }
    if (this.map.has(first)) { this.map = new Map([[second, 1]]); }
    return this.map.has(first) ? this.map.get(this.map.get(second) as any) : 0;
  }
}
function shadowed(a: string) {
  if (map.has(a)) { const a = 'x'; return map.get(a); }
  return 0;
}

// Not reported.
if (map.has(a)) { map.get(a); }
if (map.has(a) && b) { map.get(b); }
if (map.has(a) || b) { map.get(b); }
if (map.has(a)) { map.get(b); map.get(b); }
if (map.has(a)) { map = other; map.get(b); }
if (map.has(a)) { [map] = [other, map.get(b)]; }
if (map.has(a)) { ({ x: map = other } = { x: map.get(b) }); }
if (map.has(a)) { for (map of [other]) map.get(b); }
if (map.has(a)) { let map = other; }
if (map.has(a)) { use(() => map.get(b)); }
if (map.has(key())) { map.get(b); }
if (map.has(a)) { map.get(key()); }
if (map.has(a)) { map.get(...[b]); }
if (map?.has(a)) { map.get(b); }
if (map.has(a)) { map?.get(b); }
if (map.has('1')) { map.get('1' as any); }
if (map.has(-0)) { map.get(0); }
if (map.has(a)) { map.get('a'); }
if (map.has(a)) { map['get'](b); }
do { map.get(b); } while (map.has(a));
class Cache { has(k: string) { return true; } get(k: string) { return k; } }
const cache = new Cache();
if (cache.has(a)) { cache.get(b); }
