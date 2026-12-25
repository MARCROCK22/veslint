declare const url: URL;
declare const maybe: URL | undefined;
declare const either: URL | Location;
declare const link: HTMLAnchorElement;
declare const any: any;
const scheme = 'https';

url.protocol === 'https';
url.protocol !== 'https::';
url.protocol == 'HTTPS:';
url.protocol != "Http";
'https' === url.protocol;
`https` === url.protocol;
url.protocol === `git+ssh`;
url['protocol'] === 'https';
url[`protocol`] === 'https';
url['protocol' as 'protocol'] === ('https' as string);
maybe?.protocol === 'https';
maybe!.protocol === 'https';
(maybe?.protocol)! === 'https';
new URL('a:b').protocol === 'a';

url.protocol === 'https:';
url.protocol === scheme;
url.protocol === '';
url.protocol === ':';
url.protocol === 'https://';
url.protocol === '1a';
url.protocol === 'é';
url.protocol === "a:b";
url.protocol < ('https' as string);
url.protocol + 'https';
url.host === 'https';
link.protocol === 'https';
location.protocol === 'https';
either.protocol === 'https';
any.protocol === 'https';
url.protocol === url.protocol;

switch (url.protocol) {
  case 'https':
  case 'http':
    break;
  case 'FTP:':
    break;
  case scheme:
    break;
  default:
}

switch (url.protocol) {
  case 'https':
    break;
  case 'https:':
    break;
  case 'http':
    break;
}

switch ('https') {
  case url.protocol as 'https':
    break;
}

['https', 'http:', `ws`, 'a b', scheme, , 'WSS:'].includes(url.protocol);
['https', 'http'].indexOf(url.protocol) >= 0;
(['https'] as string[]).lastIndexOf(url.protocol, 1);
['https'].includes(url.protocol, 1, 2 as never);
['https']?.includes(url.protocol);
['https'].some(x => x === url.protocol);
['https', ...['http']].includes(url.protocol);
[url.protocol].includes('https');
new Set(['https', 'http:']).has(url.protocol);
new Set<string>(['HTTPS']).has(url.protocol);
new Set(['https'] as const).has(url.protocol as 'https');
new Set('https').has(url.protocol);
export {};
