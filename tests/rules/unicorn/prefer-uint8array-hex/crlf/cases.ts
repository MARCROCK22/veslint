declare const bytes: Uint8Array;
declare const text: string;
const é = '🦄'
const encoded = Array.from(
	bytes,
	byte => byte.toString(16).padStart(2, '0'),
).join('');
const decoded = Buffer.from(
	text,
	'hex',
);
export {é, encoded, decoded};
