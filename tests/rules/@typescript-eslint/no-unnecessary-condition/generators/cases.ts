// A generator function is a function expression too.
interface Item { name: string; done: boolean }
declare const items: Item[];
declare const always: { a: number };
export const single = items.some(function* (item) { return !!item.name; });
export const truthy = items.filter(function* () { return always; });
export const several = items.filter(function* (item) { if (item.done) { return true; } return false; });
export const yields = items.find(function* (item) { yield item.done; });
export const empty = items.every(function* () {});
export const plain = items.some(function (item) { return !!item.name; });
export const asynchronous = items.filter(async function* (item) { return item.done; });
export const named = items.filter(function* pick(item) { return item; });
if (items.map(function* (item) { return item || always; })) {}
