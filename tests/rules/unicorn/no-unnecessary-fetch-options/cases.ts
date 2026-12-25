/* global fetch, Request, URL, Headers */
export {};
declare const url: string;
declare const target: URL;
declare const known: Request;
declare const either: Request | string;
declare const info: RequestInfo | URL;
declare const maybe: string | undefined;
declare const anything: any;
declare const init: RequestInit;
declare const holder: {method: string};
declare function read(): undefined;

// Empty options.
await fetch(url, {});
await fetch(url, {},);
await fetch(url, ({}));
await fetch(url, ({}),);
await fetch(url, {} as RequestInit);
await fetch(url, {} satisfies RequestInit);
await fetch(url, <RequestInit>{});
await fetch(url, {/* why */});
await fetch(url, /* before */ {});
await fetch(url, {} /* after */);
await fetch(url, {}, /* after the comma */);
await fetch(url, {}, // to the end
);
await fetch(url, {}, 1 as never);
new Request(url, {});
new Request(known, {});
new Request(url, {},);

// One property.
await fetch(url, {method: 'GET'});
await fetch(url, {method: 'get'});
await fetch(url, {method: `GET`});
await fetch(url, {method: 'GET' as const});
await fetch(url, {'method': 'GET'});
await fetch(url, {['method']: 'GET'});
await fetch(url, {[`method`]: 'GET'},);
await fetch(url, {method: 'GET',},);
await fetch(url, {/* why */ method: 'GET'});
await fetch(url, {method: 'GET'} /* after */);
await fetch(url, {method: 'GET'}, 1 as never);
await fetch(url, {body: undefined});
await fetch(url, {body: null});
await fetch(url, {body: void 0});
await fetch(url, {body: read()});
await fetch(url, {body: void read()});
await fetch(url, {window: undefined, signal: undefined});
await fetch(url, {window: null});
await fetch(url, {other: undefined} as RequestInit);
await fetch(url, {keepalive: false});
await fetch(url, {keepalive: 0 as never});
await fetch(url, {integrity: ''});
await fetch(url, {cache: 'default', credentials: 'same-origin', mode: 'cors', redirect: 'follow'});
await fetch(url, {referrer: 'about:client', referrerPolicy: ''});
await fetch(url, {headers: {}});
await fetch(url, {headers: []});
await fetch(url, {headers: new Headers()});
await fetch(url, {headers: new Headers});
await fetch(url, {headers: new Headers({})});
await fetch(url, {headers: {} as Record<string, string>});
await fetch(url, {headers: {accept: 'a'}});

// The input.
await fetch('https://example.com', {method: 'GET'});
await fetch(`https://example.com`, {method: 'GET'});
await fetch(`https://example.com/${url}`, {method: 'GET'});
await fetch(new URL('https://example.com'), {method: 'GET'});
await fetch(new Request('https://example.com'), {method: 'GET'});
await fetch(target, {method: 'GET'});
await fetch(target!, {method: 'GET'});
await fetch(known, {method: 'GET'});
await fetch(known, {body: undefined});
await fetch(either, {method: 'GET'});
await fetch(info, {method: 'GET'});
await fetch(maybe!, {method: 'GET'});
await fetch(maybe as string, {method: 'GET'});
await fetch(anything, {method: 'GET'});
class Address extends URL {}
declare const address: Address;
await fetch(address, {method: 'GET'});
class Asked extends Request {}
declare const asked: Asked;
await fetch(asked, {method: 'GET'});
function generic<T extends string, U extends URL | string, V extends Request, W>(t: T, u: U, v: V, w: W & string) {
	void fetch(t, {method: 'GET'});
	void fetch(u, {method: 'GET'});
	void fetch(v, {method: 'GET'});
	void fetch(w, {method: 'GET'});
}
declare const template: `https://${string}`;
await fetch(template, {method: 'GET'});
declare const literal: 'https://a.b' | 'https://c.d';
await fetch(literal, {method: 'GET'});
declare const branded: string & {readonly brand: unique symbol};
await fetch(branded, {method: 'GET'});

// Several properties, in one line.
await fetch(url, {method: 'GET', body: known.body});
await fetch(url, {headers: {accept: 'a'}, method: 'GET'});
await fetch(url, {headers: {accept: 'a'}, method: 'GET',});
await fetch(url, {headers: {accept: 'a'}, method: 'GET', cache: 'reload'});
await fetch(url, {method: 'GET', cache: 'default', headers: {accept: 'a'}});
await fetch(url, {method: 'GET', cache: 'default'});
await fetch(url, {method: 'GET', cache: 'default'}, 1 as never);
await fetch(url, {method: 'GET', body: null, headers: {accept: 'a'}} as RequestInit);

// Several properties, in several lines.
await fetch(url, {
	method: 'GET',
	headers: {accept: 'a'},
});
await fetch(url, {
	headers: {accept: 'a'},
	method: 'GET'
});
await fetch(url, {
	headers: {accept: 'a'},
	method: 'GET'
	,
});
await fetch(url, {
	method: 'GET'
	, headers: {accept: 'a'}
});
await fetch(url, {
	headers: {accept: 'a'}, method: 'GET',
});
await fetch(url, {
	headers: {accept: 'a'}, method: 'GET'
});
await fetch(url, {
	method: 'GET', headers: {accept: 'a'},
});
await fetch(url, {
	cache: 'reload',	 method: 'GET',
	headers: {accept: 'a'},
});
await fetch(url, {
	headers:
		{},
	cache: 'reload',
});
await fetch(url, {
	cache: 'reload', headers:
		{},
});
await fetch(url, {cache: 'reload',
	method: 'GET'});
await fetch(url, {
	// The default.
	method: 'GET',
	headers: {accept: 'a'},
});
await fetch(url, {
	method: 'GET',
	cache: 'default',
});
await fetch(url, {
	キー: 'é', method: 'GET', cache: 'reload',
} as RequestInit);

// Values.
const get = 'GET';
const nothing = undefined;
const branch = url ? 'GET' : 'get';
const changing = {method: 'GET'};
let variable = 'GET';
await fetch(url, {method: get});
await fetch(url, {method: nothing});
await fetch(url, {method: branch});
await fetch(url, {method: url ? 'GET' : 'get'});
await fetch(url, {method: url ? 'GET' : 'GET'});
await fetch(url, {method: true ? 'GET' : 'POST'});
await fetch(url, {method: changing.method});
await fetch(url, {method: holder.method});
await fetch(url, {method: variable});
await fetch(url, {method: 'G' + 'ET'});
await fetch(url, {method: (read(), 'GET')});
await fetch(url, {method: undefined ?? 'GET'});
await fetch(url, {method: later, headers: {accept: 'a'}});
await fetch(url, {[laterKey]: 'GET', headers: {accept: 'a'}});
const later = 'GET';
const laterKey = 'method';
variable = 'POST';

// Not reported.
await fetch(url);
await fetch(url, init);
await fetch(url, {...init});
await fetch(url, {...init, method: 'GET'});
await fetch(url, {method: 'GET', method: 'POST'} as RequestInit);
await fetch(url, {method: 'GET', [variable]: 'x'} as RequestInit);
await fetch(url, {method: 'POST', body: ''});
await fetch(url, {duplex: 'half'} as RequestInit);
await fetch?.(url, {});
await globalThis.fetch(url, {});
await fetch(...[url, {}] as const);
Request(url, {});
new fetch(url, {});
{
	const fetch = (...values: unknown[]) => values;
	const Request = class {
		constructor(...values: unknown[]) {}
	};
	fetch(url, {});
	new Request(url, {});
}
{
	const Headers = class {};
	const URL = class {
		constructor(value: string) {}
	};
	await fetch(url, {headers: new Headers() as never});
	await fetch(new URL('a') as never, {method: 'GET'});
}

// Reported inside others.
await fetch(new Request(url, {method: 'GET'}), {});
await fetch(url, {headers: await fetch(url, {}) as never});
