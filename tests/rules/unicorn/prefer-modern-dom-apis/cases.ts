declare const parent: Element;
declare const oldChild: Element;
declare const newChild: Element;
declare const anything: any;
declare const fake: { firstChild: { remove(): void } | null; insertBefore(a: unknown, b: unknown): void };
declare const attribute: Attr;
const none = null;
const position = 'beforebegin';

// replaceChild, fixed
parent.replaceChild(newChild, oldChild);
parent /* a */ .replaceChild(newChild, oldChild);
parent.replaceChild<Element>(newChild, oldChild);
anything?.foo, parent.replaceChild(newChild, oldChild), 1;

// replaceChild, reported alone
parent.replaceChild(newChild, /* a */ oldChild);
const used = parent.replaceChild(newChild, oldChild);
parent.replaceChild(newChild, oldChild).textContent;
parent.replaceChild(newChild, oldChild).appendChild(newChild);
const arrow = () => parent.replaceChild(newChild, oldChild);

// insertBefore, suggested
parent.insertBefore(newChild, oldChild);
if (anything) parent.insertBefore(newChild, oldChild);

// insertBefore at the start or the end
parent.insertBefore(newChild, null);
parent.insertBefore(newChild, none);
parent.insertBefore(newChild, null as null);
parent.insertBefore(newChild, parent.firstChild);
parent.insertBefore(newChild, parent['firstChild']);
parent.insertBefore(newChild, parent.firstChild!);
anything.foo.insertBefore(newChild, null);
anything.foo.insertBefore(newChild, anything.foo.firstChild);
anything.insertBefore(newChild, null,);
parent.insertBefore(newChild /* a */, null);
parent.insertBefore(newChild, null /* a */);
parent.insertBefore(/* a */ newChild, null);
parent.insertBefore<Element>(newChild, null);
const usedAgain = parent.insertBefore(newChild, null);
anything.insertBefore(newChild, null).insertBefore(oldChild, null);

// insertAdjacentText and insertAdjacentElement
parent.insertAdjacentText('beforebegin', 'text');
parent.insertAdjacentText('afterbegin', "text");
parent.insertAdjacentText('beforeend', `text`);
parent.insertAdjacentText("afterend", anything);
parent.insertAdjacentElement('beforebegin', newChild);
parent.insertAdjacentElement('beforeend', newChild);
parent.insertAdjacentText('beforebegin', /* a */ 'text');
const usedText = parent.insertAdjacentText('beforebegin', 'text');
const usedElement = parent.insertAdjacentElement('beforebegin', newChild);
(parent.insertAdjacentElement('beforebegin', newChild), 1);

// a loop
while (parent.firstChild) parent.firstChild.remove();
while (parent.lastChild) {
	parent.lastChild.remove();
}
while (anything.foo.firstChild) anything.foo.firstChild.remove();
while (parent.firstChild) {
	// a
	parent.firstChild.remove();
}
while ((parent as Element).firstChild) (parent as Element).firstChild!.remove();
while (new anything.Foo().firstChild) new anything.Foo().firstChild.remove();

// not reported
parent.replaceChild(newChild);
parent.replaceChild(newChild, oldChild, oldChild);
parent.replaceChild(...anything);
parent.replaceChild(newChild, anything.foo);
parent.replaceChild(newChild, undefined as never);
anything.foo.replaceChild(newChild, oldChild);
anything?.replaceChild(newChild, oldChild);
anything.replaceChild?.(newChild, oldChild);
parent['replaceChild'](newChild, oldChild);
parent.insertBefore(newChild, oldChild.firstChild);
parent.insertBefore(newChild, parent.lastChild);
parent.insertBefore(newChild, parent?.firstChild);
parent.insertBefore('text' as never, null);
anything().insertBefore(newChild, anything().firstChild);
fake.insertBefore(newChild, null);
attribute.insertBefore(newChild, null);
parent.insertAdjacentText('foo' as 'beforeend', 'text');
parent.insertAdjacentText(position, 'text');
parent.insertAdjacentText('beforebegin', anything.foo);
parent.insertAdjacentText('beforebegin', `a${anything}`);
anything.foo.insertAdjacentText('beforebegin', 'text');
parent.insertAdjacentHTML('beforebegin', 'text');
while (parent.firstElementChild) parent.firstElementChild.remove();
while (parent.firstChild) parent.lastChild!.remove();
while (parent.firstChild) oldChild.firstChild!.remove();
while (parent?.firstChild) parent.firstChild.remove();
while (parent.firstChild) { parent.firstChild.remove(); anything(); }
while (fake.firstChild) fake.firstChild.remove();
while (attribute.firstChild) attribute.firstChild.remove();

export { arrow, used, usedAgain, usedElement, usedText };
