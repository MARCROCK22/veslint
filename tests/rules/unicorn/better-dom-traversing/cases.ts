declare const element: HTMLElement;
declare const maybe: HTMLElement | null;
declare const list: string[][];
declare const props: { children: Node[] };
declare const node: { children: string[]; childNodes: [string]; parentElement: { parentElement: string } };
declare const anything: any;

// reported
element.childNodes[0];
element.children[0];
(element.childNodes)[0];
((element.children))[0].textContent;
element.children[1];
element.children[0].children[1];
element.children[1].children[0].children[2];
element!.childNodes[0];
anything.children[0];
anything.childNodes[0x0];
element.children[/* the first */ 0];
element.children[0 /* é */];
element.parentElement!.parentElement;
anything.parentElement.parentElement;
anything.parentElement.parentElement.parentElement;
anything.parentElement.parentElement.id;
(anything.parentElement).parentElement;
element.querySelector('.a')!.querySelector('.b');
anything.querySelector('.a').querySelector('.b');
anything.querySelector(".a").querySelector(".b").querySelector(`.ñ`);
anything.querySelector('.a').querySelector(".it's");
document.querySelector('.a').querySelector('.b');
window.document.querySelector('.a').querySelector('.b');
globalThis.document.querySelector('.a').querySelector('.b').id;
(await anything).querySelector('.a').querySelector('.b');
(anything || element).querySelector('.a').querySelector('.b');
anything.querySelector('.a, .c').querySelector('.b');
anything.querySelector(':scope > .a').querySelector('.b');
anything.querySelector('.a') /* then */ .querySelector('.b');
anything.querySelector(selector()).querySelector('.b').querySelector('.c');
anything.querySelector('.a').querySelector('.b').querySelector(selector());
new (anything.querySelector('.a').querySelector('.b'))();
new anything.childNodes[0]();

// not reported
element.childNodes[1];
element.childNodes[-0];
element.childNodes['0'];
element.childNodes[0.5];
element.childNodes[index()];
element.children?.[0];
element?.children[0];
element['children'][0];
element.children[0] = anything;
element.children[0]++;
delete anything.children[0];
[anything.children[0]] = [element];
props.children[0];
anything.props.children[0];
node.children[0];
node.childNodes[0];
node.children[1];
list[0][0];
element.parentElement;
element.parentElement?.parentElement;
anything.parentNode.parentElement;
anything['parentElement'].parentElement;
anything.querySelector('.a');
anything.querySelector('.a')?.querySelector('.b');
maybe?.querySelector('.a').querySelector('.b');
anything.querySelector('.a').querySelectorAll('.b');
anything.querySelector('.a', 1).querySelector('.b');
anything.querySelector(selector()).querySelector('.b');
'text'.children[0];
[1].childNodes[0];
(() => {}).children[0];
class Custom {
	children = ['a'];
	first() {
		return this.children[0];
	}
}

declare function selector(): string;
declare function index(): number;
export { Custom };
