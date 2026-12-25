export {};
type Nullable = string | null;
declare const foo: any, bar: any, element: Element, gl: WebGL2RenderingContext, sender: RTCRtpSender, options: any;
declare const names: [string, string];
declare function useRef<T>(value?: T, extra?: unknown): { current: T };
declare const React: { useRef: typeof useRef };

// Literals.
const plain = null;
var again = null;
var one = 1, two = null, three = 3;
let first = null;
let typed: string | null = null;
let commented /* a */ = null;
let inside = /* b */ null;
let grouped = ((null)), after = (null) /* c */;
let é = (/* é */ null), emoji = '😀', last = null;
let { a } = null as any, { b } = null!;
let [d] = (null);
let wrapped = null as unknown;
let asserted = <unknown>null, satisfied = null satisfies unknown, forced = null!;
for (let i = null; i; ) {}
for (const x of [null, undefined, null]) {}
using resource = null;
async function dispose() { await using other = null; return null; }
class Fields { value = null; static other: string | null = null; #secret = null; accessor kept = null; [`a`] = null }
enum Numbers { One = 1 }
const list = [null, , null], record = { null: null, a: null, [null!]: 1, 'null': 'null' };
const template = `${null} null`, regexp = /null/;
export default null;
delete null;
delete ((null));
delete (null as unknown);
delete (<unknown>null);
delete [null][0];
void null; !null; typeof null; -null;

// Returns.
function read() { return null; }
function parenthesized() { return (null); }
function keep() { return (/* keep */ null); }
function keepAfter() { return (null /* keep */); }
function trailing() { return null /* keep */; }
function cast() { return null as Nullable; }
function assertion() { return null!; }
function comma() { return foo, null; }
const arrow = () => null, block = () => { return(null) };
function shadowed(undefined: any) { let value = null; if (foo == null) { return null } foo(null); return (/* keep */ null); }
function declares() { { const undefined = 1; foo(null); } return null; }
function typeOnly() { type undefined = 1; return null; }

// Comparisons.
if (foo == null) {}
if (null != foo) {}
if (foo == (null)) {}
if (foo == null! || null as any != foo) {}
if (foo === null || null !== foo || foo === (null as any) || (<any>null) !== foo) {}
if (foo > null || foo + null || foo == [null]) {}
foo = foo ?? null;
foo ||= null;
foo = bar ? null : (null);
switch (foo) { case null: break; default: null }
throw null;

// Arguments that are always fine.
Object.create(null);
Object.create(null, { value: { value: null } });
Object.create((null));
Object.create(null as any);
Object.create(null!, {});
Object?.create(null);
Object.create?.(null);
Object['create'](null);
Object.create(bar, null);
Object.create(null, bar, bar);
Object.create(null, ...bar);
new Object.create(null);
Object.setPrototypeOf(foo, null);
Reflect.setPrototypeOf(foo, null);
Object.setPrototypeOf(null, foo);
Reflect?.setPrototypeOf(foo, null);
foo.setPrototypeOf(bar, null);
foo.insertBefore(bar, null);
foo?.insertBefore(bar, null);
foo.insertBefore?.(bar, null);
foo.insertBefore(null, bar);
foo.insertBefore(...bar, null);
useRef(null);
useRef?.(null);
React.useRef(null);
React?.useRef(null);
React.useRef(null as any);
useRef(null, null);
new useRef(null);

// Arguments the types ask to be null, or not.
document.createElementNS(null, 'element');
document.createElementNS(null, 'element', options);
document.createElementNS(null);
document.createAttributeNS(null, 'attribute');
document.createAttributeNS((null), 'attribute');
document.createAttributeNS(null as null, 'attribute');
element.getAttributeNS(null, 'attribute');
element?.getAttributeNS(null, 'attribute');
element.getAttributeNS(null);
element.getAttributeNS(null, ...names);
element['getAttributeNS'](null, 'attribute');
element.setAttributeNS(null, 'attribute', 'value');
element.setAttributeNS('', 'attribute', null);
element.lookupNamespaceURI(null);
document.lookupPrefix(null);
document.implementation.createDocument(null, 'root');
document.createTreeWalker(document, 0, null);
document.createElementNS('', null);
gl.bindBuffer(gl.ARRAY_BUFFER, null);
gl.bindBuffer?.(gl.ARRAY_BUFFER, null);
gl.bindBuffer(null, foo);
gl.bindTexture(gl.TEXTURE_2D, null);
gl.useProgram(null);
gl.useProgram(null, foo);
gl.bindVertexArray(null);
sender.replaceTrack(null);
sender?.replaceTrack?.(null);
foo.replaceTrack(null);
foo.bindBuffer(1, null);
foo.bindBuffer(null, 1);
foo.removeAttributeNS(null, 'a');
foo.createElementNS(null, 'a', 'b', 'c');
new Response(null);
new foo.useProgram(null);
new Blob(null);
new Proxy({}, null);
JSON.stringify(foo, null, 2);
[1].push(null);
Promise.resolve(null);
new Map<string, null>([['a', null]]);
structuredClone(null);
window.addEventListener('click', null);
window.matchMedia('').addListener(null);
history.pushState(null, '');
new XMLHttpRequest().send(null);
window.open('')!.opener.onmessage = null;
declare function takes(value: Nullable): void;
declare function takesOptional(value?: Nullable): void;
declare const localGl: { useProgram(value: Nullable): void; bindBuffer(target: number, value: Nullable): void };
takes(null);
takes?.(null);
takesOptional(null);
localGl.useProgram(null);
localGl.bindBuffer(1, null);
((value: Nullable) => {})(null);
class Receiver { constructor(value: Nullable) {} set value(value: Nullable) {} static create(value: Nullable) { return new this(value); } }
new Receiver(null);
Receiver.create(null);
class Derived extends Receiver { constructor() { super(null); } }

// Assignments to properties of the DOM.
document.body.onclick = null;
document.body.onclick = (/* clear */ null);
document.body.onclick = null as null;
document.body['onclick'] = null;
document.body.onclick ??= null;
document.body.onclick = document.body.onkeydown = null;
document.createAttribute('x').textContent = null;
const video = document.createElement('video'), property = 'srcObject';
video.srcObject = null;
video[property] = null;
video[`srcObject`] = null!;
video.currentTime = null;
video.missing = null;
let key = 'srcObject';
video[key] = null;
new Receiver('a').value = null;
foo.srcObject = null;
(video as any).srcObject = null;
video!.srcObject = null;
[video.srcObject] = [null];
({ a: video.srcObject = null } = foo);

// Types.
type Union = string | null;
type Kept = string | /* keep */ null;
type Quoted = 'null';
type Undefined = undefined | (null);
type Nested = Array<string | null>;
type Conditional = Union extends null ? null : { a: null }['a'];
function returns(): null { return null!; }
function parameter(this: null, value: null | undefined, ...rest: null[]): value is null { return true; }
interface Shape { value: null; (value: null): null }
useRef<HTMLElement | null>(null);
React.useRef<HTMLElement | null>(null);
useRef<null>(null);
useRef<(null | HTMLElement)>(null);
useRef<HTMLElement | null | undefined>(foo);
useRef<HTMLElement | null>();
useRef<HTMLElement | null>(foo, foo);
useRef?.<HTMLElement | null>(foo);
React['useRef']<HTMLElement | null>(foo);
React?.useRef<HTMLElement | null>(foo);
useRef<Array<string | null>>([]);
useRef<{ value: string | null }>({ value: 'a' });
useRef<HTMLElement & null>(foo);
new Map<string | null, null>();
