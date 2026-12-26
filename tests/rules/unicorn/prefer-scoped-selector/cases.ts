declare const element: HTMLElement;
declare const fragment: DocumentFragment;
declare const frame: HTMLIFrameElement;
declare const selector: string;
declare const anything: any;

// suggested
element.querySelector('div span');
element.querySelector("> div");
element.querySelector(`div + span`);
element.querySelectorAll('div ~ span');
element.querySelectorAll('div>span');
element?.querySelector('div span');
element.querySelector?.('div span');
element.querySelector /* a */ (/* b */ 'div\tspan' /* c */);
element.querySelector('div:not(a, b) span');
element.querySelector(':is(a, b) > c');
element.querySelector('::scope a');
element.querySelector(':scoped a');
element.querySelector(':scope-a a');
element.querySelector('\\:scope a');
element.querySelector('[a=":scope"] a');
element.querySelector('/* :scope */ a b');
element.querySelector('a /* b');
element.querySelector('a /* b */ c');
element.querySelector('div  \n span');
element.querySelector('a:has(> b) c');
fragment.querySelector('div span');
(element as HTMLElement).querySelector('div span');
frame.contentDocument!.body.querySelector('div span');
anything.attachShadow.querySelector('a b');
anything['shadowRoot'].querySelector('a b');

// reported alone
element.querySelector('div span, a');
element.querySelector('a, div span');
element.querySelector(':scope a, div span');
element.querySelector('a b, c d');
element.querySelector(':scope a, :scope b, c > d');

// not reported
element.querySelector('div');
element.querySelector('');
element.querySelector('  ');
element.querySelector(' div ');
element.querySelector('div, span');
element.querySelector(':scope div span');
element.querySelector(':SCOPE > div');
element.querySelector(':scope a, :scope b c');
element.querySelector(':is(a b)');
element.querySelector('[a="b c"]');
element.querySelector('a\\ b');
element.querySelector('div:not(a, b)');
element.querySelector('a /* b c */');
element.querySelector(selector);
element.querySelector(`div ${selector}`);
element.querySelector('a b' as string);
element.querySelector('a b', 'c');
element.querySelector(...anything);
element['querySelector']('a b');
document.querySelector('a b');
document?.querySelector('a b');
window.document.querySelector('a b');
globalThis.document.querySelector('a b');
element.shadowRoot!.querySelector('a b');
element.shadowRoot?.querySelector('a b');
element.ownerDocument.querySelector('a b');
frame.contentDocument!.querySelector('a b');
element.attachShadow({ mode: 'open' }).querySelector('a b');
document.createDocumentFragment().querySelector('a b');
new DOMParser().parseFromString('', 'text/html').querySelector('a b');
(element.getRootNode() as Document).querySelector('a b');
[].querySelector('a b');
querySelector('a b');
element.querySelector('\ud83d b');
element.querySelector('\ud83d');

declare function querySelector(selector: string): void;
export {};
