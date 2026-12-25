// unicorn/prefer-top-level-await

declare function load(): Promise<number>;
declare function use(value: unknown): void;
declare const anything: any;
declare const promise: Promise<number>;
declare const plain: { then(): void; catch(): void; finally(): void };
declare const schema: any;
declare const userSchema: any;
declare const z: any;
declare const Effect: any;

// promises
promise.then(value => use(value));
promise.catch(use);
promise.finally(() => {});
promise.then(use).catch(use);
promise.then(use).catch(use).finally(() => {});
promise.then(use)!.catch(use);
(promise.then(use) as any).catch(use);
load().then(use);
load()?.then(use);
anything?.then?.(use);
anything.then?.(use).catch(use);
anything['then'](use);
new Promise(use).then(use);
plain.then();
plain.catch();
plain.finally();
use(promise.then(use));
if (anything) promise.then(use);
for (const item of anything) item.then(use);
{ promise.then(use); }
export default promise.then(use);
export const exported = promise.then(use);
const kept = promise.then(use);
const kept2 = promise.then(use)!;
let assigned: any;
assigned = promise.then(use);
assigned ??= promise.then(use);
assigned ||= promise.then(use);
assigned &&= promise.then(use);
assigned += promise.then(use);
assigned = (promise.then(use) as any)!;
await promise.then(use);
await (promise.then(use) as any);
void promise.then(use);
void (promise.then(use), 1);
await Promise.all([promise.then(use), load().catch(use)]);
await Promise.allSettled([anything ? promise.then(use) : load().then(use)]);
await Promise.any([anything && promise.then(use), promise.then(use) && anything, promise.then(use) || anything, promise.then(use) ?? 1]);
await Promise.race([anything?.then(use), promise.then(use) ? 1 : 2]);
await Promise.all([promise.then(use)], 1);
await Promise.all([[promise.then(use)]]);
await Promise.all([...promise.then(use) as any]);
await Promise.try([promise.then(use)] as any);
await Promise.all([promise.then(use)!]);
Promise['all']([promise.then(use)]);

// schemas
schema.catch(use);
userSchema.catch(use);
schema.optional().catch(use);
schema.nullable().nullish().default(1).catch(use);
schema.optional.catch(use);
schema.min(1).catch(use);
schema.parse(1).catch(use);
schema.parseAsync(1).catch(use);
schema?.optional().catch(use);
schema.then(use);
schema.finally(use);
schema().catch(use);
anything.schema.catch(use);
z.string().catch(use);
z.string().min(1).catch(use);
z.coerce.number().catch(use);
z.coerce().catch(use);
z.coerce.catch(use);
z.catch(use);
z().catch(use);
z.string.catch(use);
z.object({}).coerce.string().catch(use);
z.coerce.coerce.string().catch(use);
z.string().spa(1).catch(use);
z.string().safeParse(1).catch(use);
z.string().safeParseAsync(1).catch(use);
z['string']().catch(use);
z.string().then(use);
z?.string().catch(use);
Effect.catch(use);
Effect.then(use);
Effect.foo.catch(use);

// IIFEs
(async () => { await load(); })();
(async function () { await load(); })();
(async function named() { await load(); })();
(async (value: number) => value)(1);
(async function* () {})();
(() => {})();
(function () {})();
(async () => {})().then(use);
(async () => {})().catch(use);
(async () => {})?.();
!async function () {}();
void (async () => {})();
await (async () => {})();
const iife = (async () => {})();
(async () => { (async () => {})(); })();
(async () => {} )()!;
((async () => {}) as any)();

// identifiers
async function run() { return 1; }
async function* stream() {}
function plainRun() {}
const arrow = async () => 1;
const expression = async function () { return 1; };
const streaming = async function* () {};
let replaced = async () => 1;
var old = async () => 1;
const { destructured } = async () => 1;
const alias = run;
run();
stream();
plainRun();
arrow();
expression();
streaming();
replaced();
old();
destructured();
alias();
run?.();
run()!;
(run() as any);
run() as any;
run().then(use);
run().toString();
(run()).toString();
run()!.toString();
run()();
run()``;
run() ** 2;
run()! ** 2;
(run()) ** 2;
2 ** run();
-run();
run() + run();
use(run());
use([run()]);
`${run()}`;
void run();
await run();
const result = run();
assigned = run();
[run()].map(use);
Promise.all([run(), run?.()]);
if (run()) use(1);
for (const item of [run()]) use(item);
export { run, arrow as default2 };
(anything, run());
anything ? run() : arrow();
anything && run();
overloaded(1);
function overloaded(value: number): Promise<void>;
function overloaded(value: string): Promise<void>;
async function overloaded(value: unknown): Promise<void> {}
async function twice() {}
var twice2 = twice;
twice2();

// not at the top level
function wrapper() { promise.then(use); run(); (async () => {})(); }
const wrapped = () => promise.then(use);
class Wrapper {
	field = promise.then(use);
	static { run(); }
	[anything(run())]() {}
}
class Derived extends (promise.then(use) as any) {}
namespace Space { run(); promise.then(use); }
enum Kind { A = anything(run()) }
