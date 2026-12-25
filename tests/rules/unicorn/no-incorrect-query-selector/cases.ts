declare const element: Element;
declare const anything: any;
declare const selector: string;
const elements = document.querySelectorAll('a');
const one = document.querySelector('a');
let mutable = document.querySelectorAll('a');

// the first match
document.querySelectorAll('a')[0];
document.querySelectorAll('a')[0].textContent;
(document.querySelectorAll('a'))[0];
document.querySelectorAll('#a')[0];
document.querySelectorAll('a').item(0);
document.querySelectorAll('#a').item(0);
anything.querySelectorAll('a').at(0);
document.querySelectorAll('a')/* a */[0];
document.querySelectorAll('a')[/* a */ 0];
document.querySelectorAll(/* a */ 'a')[0];
document.querySelectorAll('a').item(/* a */ 0);
element.querySelectorAll<HTMLElement>('a')[0];
element.querySelectorAll('a')[0].querySelectorAll('b')[0];

// a simple id
document.querySelectorAll('#a');
document.querySelectorAll(`#a-b_1`);
element.querySelectorAll("#-a").length;
document.querySelectorAll('#a')[1];
document.querySelectorAll('#a').forEach(() => {});
document.querySelectorAll('#a')[Symbol.iterator];

// a condition
if (document.querySelectorAll('a')) {}
if (!document.querySelectorAll('a')) {}
if (!!document.querySelectorAll('a')) {}
if (elements) {}
if (!elements) {}
if (elements && anything) {}
if (!(elements || anything)) {}
if (Boolean(elements)) {}
if (/* a */ elements) {}
if (!/* a */ elements) {}
if (!elements /* a */) {}
while (elements) { break; }
do {} while (!elements);
for (; elements;) { break; }
elements ? 1 : 2;
document.querySelectorAll('#a') ? 1 : 2;

// a comparison
if (document.querySelectorAll('a') === null) {}
if (document.querySelectorAll('a') != undefined) {}
if (null == elements) {}
if (undefined !== elements) {}
if (document.querySelector('a') === undefined) {}
if (one !== undefined) {}
if (undefined === one) {}
const compared = elements === null;

// not reported
document.querySelectorAll('a');
document.querySelectorAll('a')[1];
document.querySelectorAll('a')?.[0];
document.querySelectorAll('a')?.item(0);
document.querySelectorAll('a').item(1);
document.querySelectorAll('a').item?.(0);
document?.querySelectorAll('a')[0];
document.querySelectorAll('a', 'b')[0];
document['querySelectorAll']('a')[0];
document.querySelectorAll('#a b');
document.querySelectorAll('#1');
document.querySelectorAll('#ñ');
document.querySelectorAll(selector);
anything.querySelectorAll('a')[0] = 1;
delete anything.querySelectorAll('a')[0];
[].querySelectorAll('a')[0];
if (mutable) {}
if (one) {}
if (one === null) {}
if (one == undefined) {}
if (document.querySelector('a') != undefined) {}
if (elements.length) {}
if (elements > null) {}
if (elements === selector) {}
elements && anything;
anything(elements);
function f(undefined: unknown) {
	return elements === undefined || one === undefined;
}
mutable = elements;

export { compared, f };
