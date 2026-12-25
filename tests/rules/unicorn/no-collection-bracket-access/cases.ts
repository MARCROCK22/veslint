// unicorn/no-collection-bracket-access: entries of a Map, Set, WeakMap or WeakSet read, written or
// deleted as properties.
declare const map: Map<string, number>;
declare const readonlyMap: ReadonlyMap<string, number>;
declare const weakMap: WeakMap<object, number>;
declare const set: Set<string>;
declare const readonlySet: ReadonlySet<string>;
declare const weakSet: WeakSet<object>;
declare const holder: { map: Map<string, any> };
declare const maybe: Map<string, number> | undefined;
declare const other: Map<string, number> | { [key: string]: number };
declare const key: string;
declare function getMap(): Map<string, any>;
declare let flag: boolean;

const r1 = map['foo'];
const r2 = readonlyMap[key];
const r3 = weakMap[key as any];
const r4 = set[0];
const r5 = readonlySet[`é😀`];
const r6 = weakSet['foo'];
const r7 = maybe?.['foo'];
const r8 = (map as Map<string, number>)[key];
const r9 = map![key];
const r10 = getMap()['a']['b'];
const r11 = other[key];

map['foo'] = 1;
map[key] = (1, 2);
map[(key, 'b')] = 1;
weakMap['foo'] = 1;
set['foo'] = 1;
map['foo'] += 1;
map['foo']++;
[map['foo']] = [1];
({ a: map['foo'] } = { a: 1 });
for (map['foo'] of [1]) { }
(map['foo'] as any) = 1;
(map)['foo'] = 1;
holder.map['foo'] = /* value */ 1;
holder.map['foo'] = (/* value */ 1);
holder.map[/* key */ 'foo'] = 1;
getMap()['foo'] = 1;
(flag ? map : map)['foo'] = 1;
const assigned = map['foo'] = 1;
if (flag) map['foo'] = 1;

delete map['foo'];
delete weakMap[key];
delete set['foo'];
delete maybe?.['foo'];
delete (map['foo']);
delete holder.map[key, 'foo'];
void delete map['foo'];
const tail = flag
delete map['foo']
const before = flag
;(map)['foo'] = 1

class Registry extends Map<string, number> {
  read() {
    this['foo'] = 1;
    delete this['foo'];
    return this['foo'];
  }
}

// The keys of the prototype.
const p1 = map['get'];
const p2 = map[Symbol.iterator];
const p3 = weakMap[Symbol.toStringTag];
const p4 = weakMap[Symbol.iterator];
const p5 = weakSet['clear'];
const p6 = set['union'];
const p7 = map[flag ? 'get' : 'set'];
const p8 = map[flag ? 'get' : 'foo'];
const p9 = map['__proto__'];
const iterator = Symbol.iterator;
const p10 = map[iterator];
const p11 = map['g' + 'et'];
const p12 = map[key || 'get'];
const p13 = set[Symbol['iterator']];
const p14 = map[flag ? Symbol.iterator : 'get'];
const p15 = map[holder ? 'a' : (flag = true, 'b')];
const p16 = map[Symbol.for('a')];
const p17 = map['constructor'];
let letKey = 'get';
const p18 = map[letKey];

// Not reported.
const n1 = other;
const n2 = map.get('foo');
const n3 = map.size;
const n4 = holder['map'];
{
  class Map<K, V> { [key: string]: any; }
  const own = new Map<string, number>();
  own['foo'] = 1;
}
function shadow(map: Record<string, number>, set: any) {
  return map['foo'] + set['foo'];
}
