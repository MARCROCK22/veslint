/* global Buffer */
interface Buffer {buffer: ArrayBuffer; byteOffset: number | undefined; byteLength: number}
function foo(data: Buffer) { Buffer.from(data.buffer); }
