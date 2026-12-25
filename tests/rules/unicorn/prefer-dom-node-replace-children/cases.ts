declare const element: HTMLElement;
declare const maybe: HTMLElement | null;
declare const node: Node;
declare const fragment: DocumentFragment;
declare const shadow: ShadowRoot;
declare const text: Text;
declare const template: HTMLTemplateElement;
declare const either: HTMLTemplateElement | HTMLDivElement;
declare const custom: { innerHTML: string };
declare const compatible: { innerHTML: string; replaceChildren(...nodes: Node[]): void };
declare const optional: { innerHTML: string; replaceChildren(first?: Node): void };
declare const needsOne: { innerHTML: string; replaceChildren(first: Node): void };
declare const anything: any;
declare const unknown: unknown;
declare let value: any;

// fixed
element.innerHTML = '';
element.innerHTML = "";
element.innerHTML = ``;
element.innerHTML = '' as string;
element['innerHTML'] = '';
shadow.innerHTML = '';
anything.innerHTML = '';
anything.ñ.innerHTML = '';
anything[0].innerHTML = '';
(element).innerHTML = '';
(value ? element : anything).innerHTML = '';
(anything as HTMLElement).innerHTML = '';
compatible.innerHTML = '';
optional.innerHTML = '';
maybe!.innerHTML = '';
document.body.innerHTML = '';
document.createElement('div').innerHTML = '';
value = 1
;(value || element).innerHTML = ''
if (value) element.innerHTML = '';
while (element.firstChild) element.removeChild(element.firstChild);
while (element.lastChild) {
	element.removeChild(element.lastChild);
}
while (fragment.firstChild) fragment.removeChild(fragment.firstChild)
while (document.body.firstChild) document.body.removeChild(document.body.firstChild);
element.replaceChildren();
element.append('text');
element.replaceChildren(); element.prepend(`text`, 1, null);
value = 1
element.replaceChildren()
element.append('text' as string);
element.replaceChildren(); /* kept */
element.append('ñ');

// suggested
element.replaceChildren();
element.append(node);
element.replaceChildren();
element.append(...value);
document.body.replaceChildren();
document.body.append('text');
document.replaceChildren();
document.append('text');
fragment.replaceChildren();
fragment.append(/x/);

// reported alone
value = element.innerHTML = '';
element.innerHTML = /* comment */ '';
const arrow = () => element.innerHTML = '';
while (element.firstChild) {
	// comment
	element.removeChild(element.firstChild);
}
element /* comment */ .replaceChildren();
element.append('text');

// not reported
element.innerHTML = ' ';
element.innerHTML += '';
element.innerHTML = value;
element.outerHTML = '';
element[value] = '';
maybe?.replaceChildren();
template.innerHTML = '';
either.innerHTML = '';
custom.innerHTML = '';
needsOne.innerHTML = '';
fragment.innerHTML = '';
document.innerHTML = '';
window.innerHTML = '';
window.document.innerHTML = '';
text.innerHTML = '';
node.innerHTML = '';
(unknown as Text).innerHTML = '';
[].innerHTML = '';
document.createElement('template').innerHTML = '';
document.createElement('TEMPLATE').innerHTML = '';
document.createElementNS('http://www.w3.org/1999/xhtml', 'template').innerHTML = '';
document.createElementNS(value, 'template').innerHTML = '';
{
	const tag = 'template';
	const created = document.createElement(tag);
	created.innerHTML = '';
}
while (node.firstChild) node.removeChild(node.firstChild);
while (element.firstChild) element.removeChild(element.lastChild!);
while (element.firstChild) node.removeChild(element.firstChild);
while (element.firstElementChild) element.removeChild(element.firstElementChild);
while (element?.firstChild) element.removeChild(element.firstChild);
while (maybe?.firstChild) maybe?.removeChild(maybe?.firstChild);
while (element.firstChild) {
	element.removeChild(element.firstChild);
	value++;
}
element.replaceChildren('text');
element.append('text');
element.replaceChildren();
anything.append('text');
element.replaceChildren();
element.append();
element.replaceChildren();
value++;
element.append('text');
value = element.replaceChildren();
element.append('text');
node.replaceChildren();
node.append('text');
export { arrow };
