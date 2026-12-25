// A generator function is a function expression too.
export const plain = new Promise(function* (resolve) { return resolve; } as any);
export const named = new Promise(function* named(resolve: any) { return resolve(1); } as any);
export const direct = new (Promise as any)(function* (resolve: any) { return resolve(1); });
// @ts-expect-error: a generator is no executor.
export const bare = new Promise(function* (resolve) { return resolve(1); });
// @ts-expect-error: a generator is no executor.
export const nothing = new Promise(function* (resolve) { resolve(1); return; });
// @ts-expect-error: a generator is no executor.
export const inner = new Promise(async function* (resolve) { function read() { return 1; } return void read(); });
export const other = new Promise<number>(resolve => { (function* () { return 1; })(); resolve(1); });
