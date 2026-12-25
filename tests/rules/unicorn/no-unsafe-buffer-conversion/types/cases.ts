interface Buffer extends Uint8Array {}
declare const buffer: Buffer;
declare namespace Opaque { interface Buffer { read(): number } }
declare const opaque: Opaque.Buffer;
declare const opaqueAndMore: Opaque.Buffer & {tag: 1};
declare namespace Shaped { interface Buffer { buffer: ArrayBuffer; byteOffset: number; byteLength: number } }
declare const shaped: Shaped.Buffer;
declare namespace Loose { interface Buffer { buffer: ArrayBuffer | SharedArrayBuffer; byteOffset: 1 | 2; byteLength: number } }
declare const loose: Loose.Buffer;
declare namespace Wrong { interface Buffer { buffer: string; byteOffset: number; byteLength: number } }
declare const wrong: Wrong.Buffer;
declare namespace Partial_ { interface Buffer { buffer: ArrayBuffer } }
declare const partial: Partial_.Buffer;
declare namespace Maybe { interface Buffer { buffer: ArrayBuffer; byteOffset: number | undefined; byteLength: number } }
declare const maybe: Maybe.Buffer;
declare const opaqueView: Opaque.Buffer & {buffer: ArrayBuffer};
declare namespace Alias { type Buffer = {buffer: ArrayBufferLike; byteOffset: number; byteLength: number} }
declare const alias: Alias.Buffer;
declare const union: Opaque.Buffer | Uint8Array;
interface Sub extends DataView {}
declare const sub: Sub;
class Uint8 { buffer = new ArrayBuffer(1); }
new Uint8Array(buffer.buffer);
new Uint8Array((opaque as any as Opaque.Buffer & Opaque.Buffer).buffer);
new Uint8Array(opaque.buffer);
new Uint8Array(opaqueAndMore.buffer);
new Uint8Array(shaped.buffer);
new Uint8Array(loose.buffer);
new Uint8Array(wrong.buffer as any);
new Uint8Array(wrong.buffer);
new Uint8Array(partial.buffer);
new Uint8Array(maybe.buffer);
new Uint8Array(opaqueView.buffer);
new Uint8Array(alias.buffer);
new Uint8Array(union.buffer);
new Uint8Array(sub.buffer);
new Uint8Array(new Uint8().buffer);
opaque.buffer.slice(0);
export {};
