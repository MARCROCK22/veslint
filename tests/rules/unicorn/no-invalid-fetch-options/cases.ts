declare const url: string;
declare const options: RequestInit;
const head = 'head';

// Reported.
fetch(url, { body: 'a' });
fetch(url, { method: 'GET', body: 'a' });
fetch(url, { method: 'get', body: 'a' });
fetch(url, { method: head, body: 'a' } as RequestInit);
new Request(url, { method: 'HEAD', body: 'a' });
fetch(url, { 'body': 'a', ['method']: 'GET' });
fetch(url, { ...options, method: 'GET', body: 'a' });
const method = 'head';
fetch(url, { method, body: 'a' });

// Not reported.
fetch(url, { method: 'POST', body: 'a' });
fetch(url, { method: 'GET', body: undefined });
fetch(url, { method: 'GET', body: null });
fetch(url, { method: 'GET', body: void 0 });
fetch(url, { method: 'GET', ...options, body: 'a' });
fetch(url, options);
fetch(url);
fetch?.(url, { body: 'a' });
let mutable = 'get';
fetch(url, { method: mutable, body: 'a' });
mutable = 'post';
export {};

// 81.0.2: the last value of a key wins; a spread or a computed key may change them; the method of a
// `Request` is the one of its options, and a string or a `URL` has none.
function fetch81(url: string, body: string, options: RequestInit, key: string, request: Request, host: string) {
	fetch(url, { body });
	new Request(url, { ['body']: body });
	fetch(url, { body: undefined, body: 'foo=bar' });
	fetch(url, { body: 'x', ...{ body: null }, method: 'GET' });
	new Request(url, { body: 'x', ...options, method: 'HEAD' });
	fetch(url, { body: 'x', method: 'GET', [key]: null });
	fetch(url, { ...options, body: 'x', method: 'GET' });
	fetch(new Request(url, { method: 'POST' }), { body: 'x' });
	fetch(new Request(url, { method: 'POST' }), { method: 'GET', body: 'x' });
	fetch(request, { body: 'x' });
	fetch(`https://${host}/`, { body: 'x' });
	new Request(new URL(url), { body: 'x' });
	const post = new Request('https://example.com', { method: 'POST', body: 'x' });
	fetch(post, { method: 'GET' });
	fetch(post, { method: 'POST', body: null });
	new Request(new Request(post), { body: 'x' });
	return post;
}
