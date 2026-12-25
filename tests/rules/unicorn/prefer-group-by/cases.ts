interface Item { type: string; next?: { type: string } }
declare const items: Item[];
declare const maybe: Item[] | undefined;
declare const own: { reduce(fn: (a: any, b: Item) => any, initial: object): Item };
declare const anything: any;
declare function use(...all: unknown[]): void;
declare function getKey(item: Item): string;

use(items.reduce((groups: any, item) => {
  groups[item.type] ??= [];
  groups[item.type].push(item);
  return groups;
}, {}));
use(items.reduce((groups, item) => {
  (groups[item.type] ||= []).push(item);
  return groups;
}, {} as never));
use(items.reduce((groups, item) => {
  (groups[item.type] ||= []).push(item);
  return groups;
}, {}));
use(items.reduce((groups, item) => {
  const key = getKey(item);
  groups[key] = groups[key] || [];
  groups[key].push(item);
  return groups;
}, Object.create(null)));
use(items.reduce((groups, item) => {
  const key = item.type;
  (groups[key] = groups[key] ?? []).push(item);
  return groups;
}, {}));
use(items.reduce(function (groups, item) {
  const key = 'ñ 😀' + item.type;
  groups[key] ??= [];
  groups[key].push(item);
  return groups;
}, Object.create(null)));
use((items).reduce((groups, item: Item) => {
  if (groups.has(item.type)) {
    groups.get(item.type).push(item);
  } else {
    groups.set(item.type, [item]);
  }
  return groups;
}, new Map()));
use(items.reduce((groups, item) => {
  const key = { type: item.type }.type;
  const group = groups.get(key) ?? [];
  group.push(item);
  groups.set(key, group);
  return groups;
}, new Map()));
use(items.reduce((groups, item) => {
  // keep
  groups[item.type] ??= [];
  groups[item.type].push(item);
  return groups;
}, {}));
use(items.reduce(function (this: any, groups: any, item) {
  const key = this.key;
  groups[key] ??= [];
  groups[key].push(item);
  return groups;
}, {}));
use(items.reduce<Record<string, Item[]>>((groups, item, index, all) => {
  groups[item.type] ??= [];
  groups[item.type].push(item);
  return groups;
}, {}));
const typedResult: any = items.reduce((groups, item) => {
  groups[item.type] ??= [];
  groups[item.type].push(item);
  return groups;
}, Object.create(null));
use(anything.reduce((groups: any, item: any) => {
  groups[item.type] ??= [];
  groups[item.type].push(item);
  return groups;
}, {}), typedResult);

function loops() {
  const first = {};
  for (const item of items) {
    (first[item.type] ??= []).push(item);
  }

  const second = new Map();
  for (const item of items) {
    const key = getKey(item);
    if (second.has(key)) {
      second.get(key).push(item);
    } else {
      second.set(key, [item]);
    }
  }
  let third = Object.create(null);
  for (let item of [...items]) {
    third[item.type] = third[item.type] ?? [];
    third[item.type].push(item);
  }
  const fourth: Record<string, Item[]> = {};
  for (const item of items) {
    (fourth[item.type] ??= []).push(item);
  }
  const fifth = new Map<string, Item[]>();
  for (const item of items) {
    const group = fifth.get(item.type) || [];
    group.push(item);
    fifth.set(item.type, group);
  }
  const sixth = {};
  for (const item of items) {
    // keep
    (sixth[item.type] ??= []).push(item);
  }
  const seventh = {};
  const peek = () => seventh;
  const eighth = {};
  for (const item of items) {
    (eighth[item.type] ??= []).push(item);
  }
  use(first, second, third, fourth, fifth, sixth, peek, eighth);
}
function nested() {
  const result = {};
  function read() { return result; }
  use(read);
  const other = {};
  for (const item of items) {
    (other[item.type] ??= []).push(item);
  }
  return () => other;
}
function hoisted() {
  const result = {};
  for (const item of items) {
    (result[item.type] ??= []).push(item);
  }
  function read() { return result; }
  return read;
}
async function run() {
  const result = {};
  for (const item of items) {
    const key = await getKey(item);
    (result[key] ??= []).push(item);
  }
  const repeated = {};
  for (const item of items) {
    repeated[getKey(item)] ??= [];
    repeated[getKey(item)].push(item);
  }
  use(result, repeated, loops, nested, hoisted);
}

// Not reported.
use(items.reduce((groups, item) => {
  groups[item.type] ??= [];
  groups[item.type].push(item.type);
  return groups;
}, {}), run);
use(items.reduce((groups, item) => {
  groups[item.type] ??= [];
  groups[item.next].push(item);
  return groups;
}, {}));
use(items.reduce((groups, item, index) => {
  groups[index] ??= [];
  groups[index].push(item);
  return groups;
}, {}));
use(items.reduce((groups, item) => {
  groups[item.type].push(item);
  return groups;
}, {}));
use(items.reduce((groups, item) => {
  groups[item.next?.type] ??= [];
  groups[item.next?.type].push(item);
  return groups;
}, {}));
use(items.reduce((groups, item) => {
  groups[item.type] ??= [];
  groups[item.type].push(item);
  return groups;
}, { a: [] }));
use(maybe?.reduce((groups, item) => {
  groups[item.type] ??= [];
  groups[item.type].push(item);
  return groups;
}, {}));
use(own.reduce((groups, item) => {
  groups[item.type] ??= [];
  groups[item.type].push(item);
  return groups;
}, {}));
use([items[0], , items[1]].reduce((groups, item) => {
  groups[item.type] ??= [];
  groups[item.type].push(item);
  return groups;
}, {}));
use(Array(3).reduce((groups, item) => {
  groups[item.type] ??= [];
  groups[item.type].push(item);
  return groups;
}, {}));
use(items.reduce((groups, item) => {
  item = items[0];
  groups[item.type] ??= [];
  groups[item.type].push(item);
  return groups;
}, {}));
use(items.reduce(async (groups, item) => {
  groups[item.type] ??= [];
  groups[item.type].push(item);
  return groups;
}, {}));
function notLoops(Object: any) {
  const first = {};
  use();
  for (const item of items) {
    (first[item.type] ??= []).push(item);
  }
  const second = {};
  for (const item of second as Item[]) {
    (second[item.type] ??= []).push(item);
  }
  const third = {};
  for (const item of items) {
    (first[item.type] ??= []).push(item);
  }
  var fourth = {};
  for (const item of items) {
    (fourth[item.type] ??= []).push(item);
  }
  use(third, fourth, Object, notLoops);
}
