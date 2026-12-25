import { URL as NodeURL } from 'node:url';

declare const input: string;
declare const url: URL;
declare const link: HTMLAnchorElement;
declare const maybe: URL | undefined;
declare const either: URL | string;
const address = 'https://example.com/?a=1';

class Page extends URL {}
declare const page: Page;

new URLSearchParams('https://example.com/?a=1');
new URLSearchParams("http://localhost:3000?a=1");
new URLSearchParams(`ftp://example.com`);
new URLSearchParams(address);
new URLSearchParams(' https://example.com ');
new URLSearchParams('https://' + 'example.com');
new URLSearchParams(('https://example.com' as string)!);
new URLSearchParams(('https://example.com', 'https://example.org'));

// Not a full URL
new URLSearchParams('?a=1');
new URLSearchParams('a=1&b=https://example.com');
new URLSearchParams('//example.com/?a=1');
new URLSearchParams('https://');
new URLSearchParams('https://exa mple.com');
new URLSearchParams('mailto:a@example.com');
new URLSearchParams('1a://b');
new URLSearchParams('a+b.c-d://host/?q');
new URLSearchParams(input);
new URLSearchParams();
new URLSearchParams('https://example.com', input as never);
new URLSearchParams([['a', 'https://example.com']]);
new URLSearchParams({ a: 'https://example.com' });

// URL objects
new URLSearchParams(url as never);
new URLSearchParams(new URL(input) as never);
new URLSearchParams(new NodeURL(input) as never);
new URLSearchParams((url) as never);
new URLSearchParams(maybe as never);
new URLSearchParams(either as never);
new URLSearchParams(page as never);
// @ts-expect-error
new URLSearchParams(url);
// @ts-expect-error
new URLSearchParams(new URL(input));
// @ts-expect-error
new URLSearchParams(new URL(input)).get('a');
// @ts-expect-error
new URLSearchParams(input ? url : url);
// @ts-expect-error
new URLSearchParams(/* why */ url);
// @ts-expect-error
typeof new URLSearchParams(url);

// `href`
new URLSearchParams(url.href);
new URLSearchParams(url['href']);
new URLSearchParams(url["href"]);
new URLSearchParams(url[`href`]);
new URLSearchParams(url['href' as 'href']);
new URLSearchParams((url.href));
new URLSearchParams(url.href!);
new URLSearchParams(url /* a */ .href);
new URLSearchParams(url?.href as string);
new URLSearchParams(link.href);
new URLSearchParams(location.href);
new URLSearchParams(window.location.href);
new URLSearchParams(document.location['href']);
new URLSearchParams(location['href']);
new URLSearchParams(new URL(input).href).get('a');
new new URLSearchParams(url.href).constructor(input);
new URLSearchParams(url.search);
new URLSearchParams(url.hash);

const a = 1
new URLSearchParams(url.href)
const b = a
new URLSearchParams((a ? url : url).href)
export { b };
