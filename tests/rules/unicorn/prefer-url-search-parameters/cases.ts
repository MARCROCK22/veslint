import { URLSearchParams as NodeParams } from 'node:url';

declare const query: string;
declare const maybe: string | undefined;
declare const list: string[];
declare const own: { split(separator: string): string[][] };
declare const any: any;
const pairs = query.split('&');

query.split('&').map(pair => pair.split('='));
query.split("&").map(function (pair) { return pair.split("="); });
query.split(`&`).map((pair) => { return pair.split('=', 2); });
query.split('&').map((pair: string) => pair!.split('=') as [string, string]);
query.slice(1).split('&').map(pair => pair.split('='));
(query, query).split('&').map(pair => pair.split('='));
(query.split('&') as string[]).map(pair => pair.split('='));
any.split('&').map((pair: any) => pair.split('='));
'a=1&b=2'.split('&').map(pair => pair.split('='));
query.split('&').map(pair => pair.split('=')).length;

Object.fromEntries(query.split('&').map(pair => pair.split('=')));
Object.fromEntries((query.split('&').map(pair => pair.split('='))));
Object.fromEntries(query.split('&').map(pair => pair.split('=')) as [string, string][]);
Object['fromEntries'](query.split('&').map(pair => pair.split('=')));
Object.fromEntries(query.split('&').map(pair => pair.split('=')), 1 as never);
Object?.fromEntries(query.split('&').map(pair => pair.split('=')));
new Map(query.split('&').map(pair => pair.split('=') as [string, string]));
new Map<string, string>(query.split('&').map(pair => pair.split('=')) as [string, string][]);
new URLSearchParams(query.split('&').map(pair => pair.split('=')));
new URLSearchParams((query, query).split('&').map(pair => pair.split('=')),);
new NodeParams(query.split('&').map(pair => pair.split('=')));
new Set(query.split('&').map(pair => pair.split('=')));
Array.from(query.split('&').map(pair => pair.split('=')));

// With comments
query.split('&').map(/* pairs */ pair => pair.split('='));
(query /* a */).split('&').map(pair => pair.split('='));
new Map(/* a */ query.split('&').map(pair => pair.split('=') as [string, string]));

// Something else
query.split('&').map(pair => pair.split('=', 1));
query.split('&').map(pair => pair.split(':'));
query.split(';').map(pair => pair.split('='));
query.split('&', 2).map(pair => pair.split('='));
query.split('&').map((pair, index) => pair.split('='));
query.split('&').map(async pair => pair.split('='));
query.split('&').map(([pair]) => pair.split('='));
query.split('&').map(pair => query.split('='));
query.split('&').map(pair => pair.trim().split('='));
query.split('&').map<string[]>(pair => pair.split('='));
query.split('&').map(pair => { console.log(pair); return pair.split('='); });
query.split('&').flatMap(pair => pair.split('='));
query.split('&')['map'](pair => pair.split('='));
query['split']('&').map(pair => pair.split('='));
maybe?.split('&').map(pair => pair.split('='));
pairs.map(pair => pair.split('='));
list.map(pair => pair.split('='));
own.split('&').map(pair => (pair as any).split('='));

export function shadowed(URLSearchParams: unknown) {
  return query.split('&').map(pair => pair.split('='));
}

export function shadowedMap(Map: any, Object: any) {
  new Map(query.split('&').map(pair => pair.split('=')));
  Object.fromEntries(query.split('&').map(pair => pair.split('=')));
}

export function onlyType() {
  type URLSearchParams = string;
  const value: URLSearchParams = 'a';
  return value.split('&').map(pair => pair.split('='));
}
