/* global Buffer */
interface Buffer {}
function both(data: Buffer & {buffer: ArrayBuffer}) { Buffer.from(data.buffer); }
function opaque(data: Buffer) { Buffer.from(data.buffer); }
