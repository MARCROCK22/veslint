/* global atob, btoa, window */
import {Buffer as Bytes} from 'node:buffer';
import * as bufferModule from 'node:buffer';
declare const text: string;
declare const value: any;
declare const bytes: Uint8Array;
declare const maybeText: string | undefined;
declare const mixed: string | Uint8Array;
declare const holder: {bytes: Uint8Array; text: string};
declare const numbers: number[];

atob(text);
btoa(text);
window.atob(text);
globalThis.btoa(text);
atob?.(text);
const {atob: decode} = globalThis;
decode(text);
function shadow(atob: (value: string) => string) { return atob(text); }

Buffer.from(text, 'base64');
Buffer.from(text, 'base64url');
Buffer.from(text, 'BASE64');
Buffer.from(text, `base64`);
Buffer.from(text, 'hex');
Buffer.from(text, 'base64', 1 as any);
Buffer.from(text);
Buffer.from(...value, 'base64');
Buffer?.from(text, 'base64');
Buffer.from?.(text, 'base64');
Buffer['from'](text, 'base64');
Bytes.from(text, 'base64');
bufferModule.Buffer.from(text, 'base64');
globalThis.Buffer.from(text, 'base64');
Buffer.from(text, 'base64').toString();
Buffer.from(text, 'base64')!.toString();
(Buffer.from(text, 'base64') as any).length;
(await Buffer.from(text, 'base64')).length;
(value ? Buffer.from(text, 'base64') : value).length;
value[Buffer.from(text, 'base64') as any];
Buffer.from(/* keep */ text, 'base64');
Buffer.from((/* keep */ text), 'base64');
Buffer.from((text), ('base64'), );
Buffer.from(text, 'base64',);
Buffer.from(bytes as any, 'base64');
Buffer.from(bytes, 'base64' as any);
Buffer.from(numbers as any, 'base64');
Buffer.from([1, 2] as any, 'base64');
Buffer.from(value, 'base64');
Buffer.from(mixed as any, 'base64');
Buffer.from(mixed, 'base64');
Buffer.from(maybeText!, 'base64');
Buffer.from(maybeText ?? '', 'base64');
Buffer.from(value ? bytes : text, 'base64');
Buffer.from(value || bytes, 'base64');
Buffer.from(text + '==', 'base64');
Buffer.from(null as any, 'base64');
Buffer.from(12 as any, 'base64');
Buffer.from(holder.bytes as any, 'base64');
Buffer.from(holder.text, 'base64');
Buffer.from(bytes.toBase64(), 'base64');
Buffer.from(bytes.toBase64().slice(1), 'base64');
Buffer.from(bytes.toBase64().replace(/=+$/, ''), 'base64');
const decoded = typeof Buffer.from(text, 'base64');
function* generate() { yield Buffer.from(text, 'base64'); return Buffer.from(text, 'base64url'); }

Buffer.fromBase64(text);
Buffer.fromBase64(text, {alphabet: 'base64url'});
Buffer /* keep */ .fromBase64(text);
Bytes.fromBase64(...value);
Buffer?.fromBase64(text);
Uint8Array.fromBase64(text);

value.toString('base64');
value.toString('base64url');
value.toString('BASE64URL');
value.toString(`base64`);
value.toString('utf8');
value?.toString('base64');
value.toString?.('base64');
value['toString']('base64');
Buffer.from(value).toString('base64');
Buffer.concat([value]).toString('base64');
bytes.toString('base64' as any);
(bytes as any).toString('base64');
numbers.toString('base64' as any);
text.toString('base64' as any);
(text as any).toString('base64');
[1].toString('base64' as any);
holder.bytes.toString('base64' as any);
(value ? value : value).toString('base64');
bytes.toBase64().toString('base64' as any);
(1 + value).toString('base64');

bytes.toBase64().replaceAll('+', '-').replaceAll('/', '_');
bytes.toBase64().replaceAll('+', '-').replaceAll('/', '_').replace(/=+$/, '');
bytes.toBase64().replace(/\+/g, '-').replace(/\//g, '_').replaceAll('=', '');
bytes.toBase64().replace(/=+$/u, '');
bytes.toBase64().replaceAll('=', '').replaceAll('=', '');
bytes.toBase64().replaceAll('+', '-');
bytes.toBase64().replaceAll('+', '-').replaceAll('=', '');
bytes.toBase64().replace('+', '-').replace('/', '_');
bytes.toBase64().replace(/\+/gy, '-').replace(/\//g, '_');
bytes.toBase64().replaceAll(/=+$/, '');
bytes.toBase64().replaceAll(/=+$/g, '');
bytes.toBase64({}).replaceAll('=', '');
bytes.toBase64?.().replaceAll('=', '');
(bytes.toBase64()).replaceAll('=', '').length;
bytes.toBase64(/* keep */).replaceAll('=', '');
bytes.toBase64() /* lost */ .replaceAll('=', '');
bytes.toBase64()
	.replaceAll('+', '-')
	.replaceAll('/', '_')
	.replaceAll('=', '');
bytes.toBase64()!.replaceAll('=', '');
export {shadow, decoded, generate};
