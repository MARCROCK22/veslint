declare const text: any;
declare function getText(): string;
{
	let evaluations = 0; const result = Array.from(new Uint8Array((++evaluations, [0, /* keep */ 15, 255])), byte => byte.toString(16).padStart(2, '0')).join(''); JSON.stringify({evaluations, result});
}
{
	let evaluations = 0; const result = Array.from(new Uint8Array((++evaluations, [0, /* keep */ 15, 255])), byte => byte.toString(16).padStart(2, `\u{30}`)).join(``); JSON.stringify({evaluations, result});
}
{
	Buffer.from(getText(/* keep */), 'hex');
}
{
	Buffer.from(getText(/* keep */), `hex`);
}
{
	Buffer.from(getText(/* keep */), `H\u{65}X`);
}
{
	const bytes = new Uint8Array([0, 255]); [...bytes].map(byte => byte.toString(16).padStart(2, '0')).join('');
}
{
	const bytes = new Uint8Array([0, 255]); Array.from(bytes).map(byte => byte.toString(16).padStart(2, '0')).join('');
}
{
	const bytes = new Uint8Array([0, 255]); Array.from(bytes, byte => byte.toString(16).padStart(2, '0')).join('');
}
{
	const bytes = new Uint8Array([0, 255]); Array.prototype.map.call(bytes, byte => byte.toString(16).padStart(2, '0')).join('');
}
{
	const bytes = new Uint8Array([0, 255]); [].map.call(bytes, byte => byte.toString(16).padStart(2, '0')).join('');
}
{
	const bytes = new Uint8Array([0, 255]); [...bytes].map(byte => ('0' + byte.toString(16)).slice(-2)).join('');
}
{
	const bytes = new Uint8Array([0, 255]); Array.from(bytes).map(byte => ('0' + byte.toString(16)).slice(-2)).join('');
}
{
	const bytes = new Uint8Array([0, 255]); Array.from(bytes, byte => ('0' + byte.toString(16)).slice(-2)).join('');
}
{
	const bytes = new Uint8Array([0, 255]); Array.prototype.map.call(bytes, byte => ('0' + byte.toString(16)).slice(-2)).join('');
}
{
	const bytes = new Uint8Array([0, 255]); [].map.call(bytes, byte => ('0' + byte.toString(16)).slice(-2)).join('');
}
{
	const bytes = new Uint8Array([0, 255]); [].map.call(bytes, byte => ('0' + byte.toString(16)).substr(-2)).join('');
}
{
	new Uint8Array(text.match(/.{2}/g).map(pair => parseInt(pair, 16)));
}
{
	new Buffer([255]).toString('hex');
}
{
	const bytes = text; Buffer.from(bytes.buffer, bytes.byteOffset, bytes.byteLength).toString('hex');
}
{
	Buffer.fromHex(getText(/* keep */));
}
{
	Buffer.fromBase64(Buffer.fromHex('fbff').toBase64()).toHex();
}
{
	Uint8Array.fromBase64(Uint8Array.fromHex('fbff').toBase64()).toHex();
}
