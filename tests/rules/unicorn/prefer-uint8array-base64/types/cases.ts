interface Buffer extends Uint8Array { toString(encoding?: string): string }
declare const buffer: Buffer;
declare const maybe: Buffer | undefined;
declare const mixed: Buffer | string;
declare const other: Buffer | number[];
declare const view: DataView | ArrayBuffer;
declare const holder: {buffer: Buffer; text: string; bytes: Uint8Array; maybe?: Buffer};
buffer.toString('base64');
maybe?.toString('base64');
maybe!.toString('base64');
mixed.toString('base64');
other.toString('base64' as never);
view.toString('base64' as never);
holder.buffer.toString('base64');
holder.maybe?.toString('base64url');
holder.text.toString('base64' as never);
holder.bytes.toString('base64' as never);
function encode<T extends Buffer>(value: T, any: any, unknown: unknown) {
	value.toString('base64');
	any.toString('base64');
	(unknown as Buffer).toString('base64');
	(unknown as string).toString('base64' as never);
	(<Uint8Array>unknown).toString('base64' as never);
}
class Bytes extends Uint8Array {
	encode() { return [this.toString('base64' as never), super.toString('base64' as never)]; }
}
const encoded = async (load: () => Promise<Buffer>) => (await load()).toString('base64');
export {encode, Bytes, encoded};
