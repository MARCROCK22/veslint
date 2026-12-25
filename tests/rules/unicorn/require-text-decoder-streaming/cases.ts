declare const value: any;
declare const url: string;
function use(..._: unknown[]): void {}

async function simple(): Promise<string> {
	const response = await fetch(url);
	const decoder = new TextDecoder();
	let text = '';
	for await (const chunk of response.body!) {
		text += decoder.decode(chunk);
	}
	return text;
}

async function flushed(): Promise<string> {
	const {body} = await fetch(url);
	const response = await fetch(url);
	const decoder = new TextDecoder('utf-8', {fatal: true});
	let text = '';
	for await (const chunk of (response.body as any)) {
		text += decoder.decode(chunk, {});
	}
	text += decoder.decode();
	use(body);
	return text;
}

async function reading(): Promise<string> {
	const response = await globalThis.fetch(url, {});
	const reader = response.body!.getReader();
	const decoder = new TextDecoder();
	let text = '';
	while (true) {
		const {value, done} = await reader.read();
		if (done) break;
		text += decoder.decode(value, {stream: false});
	}
	return text;
}

async function blocks(): Promise<string> {
	const response = await fetch(url);
	const reader = response.body!.getReader();
	const decoder = new TextDecoder();
	let text = '';
	while (true) {
		const {done, value} = await reader.read();
		if (done) {
			break;
		}
		text += decoder.decode(value!);
	}
	return text;
}

async function commented(): Promise<string> {
	const response = await fetch(url);
	const decoder = new TextDecoder();
	let text = '';
	for await (const chunk of response.body!) {
		text += decoder.decode(chunk); // keep
	}
	let more = '';
	for await (const chunk of response.body!) {
		more += decoder.decode(chunk);
	} // after
	let last = '';
	for await (const chunk of response.body!) {
		last += decoder.decode(chunk);
	}
	// next line
	return text + more + last;
}

async function trailing(): Promise<string> {
	const response = await fetch(url);
	const decoder = new TextDecoder();
	let text = '';
	for await (const chunk of response.body!) {
		text += decoder.decode(chunk,);
	}
	// next line
	return text;
}

async function shared(): Promise<string> {
	const response = await fetch(url);
	const decoder = new TextDecoder();
	let text = '';
	for await (const chunk of response.body!) {
		text += decoder.decode(chunk);
	}
	use(decoder);
	return text;
}

async function rewritten(): Promise<string> {
	const response = await fetch(url);
	const decoder = new TextDecoder();
	let text = '';
	for await (const chunk of response.body!) {
		text += decoder.decode(chunk);
	}
	text = text.trim();
	return text;
}

async function forms(): Promise<void> {
	const response = await fetch(url);
	const decoder = new TextDecoder();
	const reader = response.body!.getReader();
	const parts: string[] = [];
	for await (const chunk of response.body!) {
		parts.push(decoder.decode(chunk));
		parts.push(decoder.decode(chunk, {stream: true}));
		parts.push(decoder.decode(chunk, undefined));
		parts.push(decoder.decode(chunk, null as any));
		parts.push(decoder.decode(chunk, value));
		parts.push(decoder.decode(chunk, {['stream']: false}));
		parts.push(decoder.decode(chunk, {stream: 0 as any}));
		parts.push(decoder.decode(chunk, {...value}));
		parts.push(decoder.decode(chunk, {stream: true, ...{stream: false}}));
		parts.push(decoder.decode(chunk, {__proto__: value} as any));
		parts.push(decoder.decode(chunk, {'stream': false, stream: true} as any));
		parts.push(decoder?.decode(chunk));
		parts.push(decoder.decode?.(chunk));
		parts.push((decoder.decode)(chunk));
		parts.push((decoder.decode!)(chunk));
		parts.push(decoder['decode'](chunk));
		parts.push(decoder.decode(chunk as Uint8Array));
		parts.push(decoder.decode(value));
		parts.push(new TextDecoder().decode(chunk));
		parts.push(new (TextDecoder as any)().decode(chunk));
		parts.push([chunk].map(item => decoder.decode(item)).join(''));
		const alias = chunk;
		parts.push(decoder.decode(alias));
	}
	for await (const chunk of response.body!.values()) parts.push(decoder.decode(chunk));
	for await (const chunk of response.body!.values({preventCancel: true})) parts.push(decoder.decode(chunk));
	for (const chunk of value) parts.push(decoder.decode(chunk));
	for await (const chunk of value) parts.push(decoder.decode(chunk));
	for await (let chunk of response.body!) parts.push(decoder.decode(chunk));
	for await (const {buffer} of response.body!) parts.push(decoder.decode(buffer));
	for (;;) {
		const result = await reader.read();
		if (result.done) break;
		parts.push(decoder.decode(result.value));
	}
	do {
		const {value: bytes, done: finished} = await reader.read();
		if (finished) break;
		parts.push(decoder.decode(bytes));
	} while (true);
	do {
		const {value = new Uint8Array()} = await reader.read();
		parts.push(decoder.decode(value));
	} while (value);
	do {
		const {value: named = new Uint8Array()} = await reader.read();
		parts.push(decoder.decode(named));
	} while (value);
	let once;
	while (!(once = await reader.read()).done) parts.push(decoder.decode(once.value));
	const single = await reader.read();
	while (value) parts.push(decoder.decode(single.value));
	decoder.decode((await reader.read()).value);
}

async function flags(): Promise<string> {
	const response = await fetch(url);
	const reader = response.body!.getReader();
	const decoder = new TextDecoder();
	let text = '', other = '';
	while (true) {
		const {done, value} = await reader.read();
		if (value) break;
		text += decoder.decode(value);
	}
	while (1) {
		const {done, value} = await reader.read();
		if (done) break;
		other += decoder.decode(value);
	}
	return text + other;
}

async function outer(): Promise<void> {
	const response = await fetch(url);
	const decoder = new TextDecoder();
	async function inner(): Promise<string> {
		let text = '';
		for await (const chunk of response.body!) text += decoder.decode(chunk);
		return text;
	}
	use(inner);
}

{
	const response = await fetch(url);
	const decoder = new TextDecoder();
	let text = ``;
	for await (const chunk of response.body!) {
		text += decoder.decode(chunk);
	}
	use(text);
}

const topResponse = await fetch(url);
const topDecoder = new TextDecoder();
let topText = '';
for await (const chunk of topResponse.body!) {
	topText += topDecoder.decode(chunk);
}

export {simple, flushed, reading, blocks, commented, trailing, shared, rewritten, forms, flags, outer, topText};
