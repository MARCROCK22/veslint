interface Buffer extends Uint8Array { toString(encoding?: string): string }
declare const buffer: Buffer;
declare const maybe: Buffer | undefined;
declare const mixed: Buffer | string;
declare const holder: {buffer: Buffer; text: string; bytes: Uint8Array};
buffer.toString('hex');
maybe?.toString('hex');
maybe!.toString('hex');
mixed.toString('hex');
holder.buffer.toString('hex');
holder.bytes.toString('hex' as never);
Array.from(buffer, byte => byte.toString(16).padStart(2, '0')).join('');
Array.from(holder.buffer, byte => byte.toString(16).padStart(2, '0')).join('');
function encode<T extends Buffer>(value: T, any: any) {
	value.toString('hex');
	any.toString('hex');
	return [...value].map(byte => ('0' + byte.toString(16)).slice(-2)).join('');
}
class Bytes extends Uint8Array {
	encode() { return [this.toString('hex' as never), super.toString('hex' as never)]; }
}
export {encode, Bytes};
