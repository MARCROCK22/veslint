import { URL as NodeURL, type URL as NodeUrlType } from 'node:url';
import type { URL as OnlyType } from 'url';

declare const input: string;
declare const url: URL;
declare const typed: NodeUrlType;
declare const only: OnlyType;
declare const imported: import('node:url').URL;
declare const maybe: URL | undefined;
declare const either: URL | string;
declare const link: HTMLAnchorElement;
declare const both: URL & { extra: string };
type Alias = URL;
declare const alias: Alias;
declare function make(): URL;
declare function text(): string;
function made(): URL {
  return new URL(input);
}

new URL(input).toString();
new NodeURL(input).toString();
(new URL(input)).toString();
(input ? new URL(input) : new URL('b', input)).toString();
(input, new URL(input)).toString();
(new URL(input) as URL).toString();
new URL(input)!.toString();
new URL(input) /* a */ .toString();
new URL(input).toString(/* a */);
(new URL(input).toString)();

url.toString();
typed.toString();
only.toString();
imported.toString();
alias.toString();
both.toString();
make().toString();
made().toString();
maybe?.toString();
maybe!.toString();
either.toString();
link.toString();
text().toString();
url['toString']();
url.toString;
url.toString.call(url);
(url.toString as () => string)();
new URLSearchParams(input).toString();

String(url);
String(new URL(input));
String((new URL(input)));
String((input, new URL(input)));
String(input ? new URL(input) : new URL(input));
String(new URL(input) as URL);
String(new URL /* a */ (input));
String(/* a */ new URL(input));
String(new URL(input), 1 as never);
String(input);
String(maybe);
String?.(url);
new String(url);

const a = 1
String((input, new URL(input)))
const b = typeof String(new URL(input))
const c = typeof(new URL(input).toString())
export { a, b, c };

export function shadowed(value: string) {
  class URL {
    constructor(public value: string) {}
  }
  const String = (x: unknown) => x;
  new URL(value).toString();
  String(new URL(value));
}

export function late() {
  const first = second.toString();
  const second = new URL(input);
  return first + second.toString();
}
