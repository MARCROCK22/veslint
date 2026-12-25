declare const element: HTMLElement;
declare const maybe: HTMLElement | undefined;
declare const map: Map<string, string>;
declare const anything: any;
declare let value: any;

// fixed
element.setAttribute('data-unicorn', '🦄');
element.setAttribute("data-foo-bar", 'zap');
element.setAttribute(`data-Foo-Bar`, (value, 'a'));
element.setAttribute('data-foo:bar', 'zap');
element.setAttribute("data-foo:it's", 'zap');
element.setAttribute('data-foo.bar', value = 'zap');
element.setAttribute('data-1a', value as string);
element.setAttribute('data-', '');
element.setAttribute('data-ñandú', '');
(element).setAttribute('data-a', '');
(value ? element : anything).setAttribute('data-a', '');
(anything as HTMLElement).setAttribute('data-a', '');
anything!.setAttribute('data-a', '');
element.setAttribute('data-a-b-1-c', /* kept */ '');
element.setAttribute('data-a', ('b' /* kept */));
for (element.setAttribute('data-a', 'a' in anything); ;) break;
for (element.setAttribute('data-a', 'a' in anything), value = 1; ;) break;
for ((element.setAttribute('data-a', 'a' in anything), value = 1); ;) break;
element.removeAttribute('data-unicorn');
element.removeAttribute("data-foo-bar");
element.removeAttribute('data-foo:bar');
element?.removeAttribute('data-foo');
element.hasAttribute('data-unicorn');
if (element.hasAttribute("data-foo-bar")) value = 1;
const has = !(element).hasAttribute('data-foo:bar');
new Foo().hasAttribute('data-a');
new Foo.hasAttribute('data-a');

// suggested
element.getAttribute('data-unicorn');
element?.getAttribute('data-unicorn');
element.getAttribute('data-foo-bar')?.length;
maybe?.getAttribute('data-foo:bar');
const got = (value || element).getAttribute(`data-a`);
element.getAttribute('DATA-A');

// reported alone
value = element.setAttribute('data-unicorn', '🦄');
element.setAttribute(/* comment */ 'data-unicorn', '🦄');
element?.setAttribute('data-unicorn', '🦄');
value = element.removeAttribute('data-unicorn');
element.getAttribute('data-unicorn' /* comment */);

// not reported
element.setAttribute('unicorn', '🦄');
element.setAttribute('data-unicorn');
element.setAttribute('data-unicorn', 'a', 'b');
element.setAttribute(value, 'a');
element.setAttribute(`data-${value}`, 'a');
element.setAttribute('data-constructor', 'a');
element.getAttribute('data-to-string');
element['setAttribute']('data-unicorn', 'a');
element.removeAttribute?.('data-unicorn');
element.hasAttribute(...['data-unicorn']);
maybe?.hasAttribute('data-unicorn');
document.getAttribute('data-unicorn');
await anything.getAttribute('data-unicorn');
await anything?.getAttribute('data-unicorn');
map.getAttribute('data-unicorn');
[].getAttribute('data-unicorn');
element.dataset.unicorn;
'unicorn' in element.dataset;

declare const Foo: any;
export { got, has };
