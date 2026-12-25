declare const a: any, b: any, f: any;
async function loops() {
  for (const x of await a) await x;
  for (const x in await a) { await x; }
  for (await a; await b; await f()) await f();
  while (await a) { if (b) { f(await b, [await a]); } }
  do { await a; } while (await b);
  for await (const x of a) { await x; }
  for await (const x of await a) { while (b) await x; }
  while (a) { for await (const x of a) { await x; } }
  for (const y of a) for await (const x of await a) { await x; }
  while (a) { const inner = async () => { await a; }; }
  while (a) { async function inner() { await a; } }
  while (a) { ({ async method() { await a; }, get g() { return 1; }, x: await b }); }
  while (a) { class Local { @(await b) x = 1; [await a] = 1; static async m() { await a; } } }
  while (a) { await (await a); }
  while (a) { (await a) as string; (await a)!; `${await a}`; a[await b]?.(await a); }
  while (a) { switch (await a) { case await b: await a; } }
  while (a) { try { await a; } catch { await b; } finally { await f; } }
  outer: while (a) { await a; continue outer; }
  while (a) { await using x = a; using y = a; await a; }
  while (a) { await using x = await a; }
  for (await using x of a) {}
  for (await using x of await a) { await x; }
  for (await using x = a; ; ) { }
  for (using x of a) {}
  for await (await using x of a) {}
  while (a) { for (await using x of a) {} }
}
await a;
while (a) await a;
for (const x of a) { await x; }
class Local { static async *all() { while (a) { yield await a; yield* await b; } } }
const arrow = async () => { while (a) return await b; };
namespace Space { while (a) { f(async () => await a); } }
export {};
