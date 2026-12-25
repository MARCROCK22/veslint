declare const bytes: Uint8Array;
declare const text: string;
const plain = bytes.toBase64()
	.replaceAll('+', '-')
	.replaceAll('/', '_');
const loaded = Buffer.from(
	text,
	'base64'
);
const é = '🦄', url = Buffer.from(text, 'base64url');
export {plain, loaded, é, url};
