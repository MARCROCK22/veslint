declare const element: Element;
declare const other: Element;
declare const condition: boolean;
declare const name: string;
declare const value: string;
declare const anything: any;
class Store {
	setAttribute(name: string, value: string) {}
	removeAttribute(name: string) {}
	hasAttribute(name: string) { return true; }
}
const store = new Store();

// fixed: the attribute's own condition
if (element.hasAttribute('hidden')) {
	element.removeAttribute('hidden');
} else {
	element.setAttribute('hidden', '');
}
if (!element.hasAttribute('hidden')) element.setAttribute('hidden', '');
else element.removeAttribute('hidden');
if (!!element.hasAttribute(name)) element.removeAttribute(name); else element.setAttribute(name, ``);
element.hasAttribute('hidden') ? element.removeAttribute('hidden') : element.setAttribute('hidden', '');
anything
if (anything?.hasAttribute('hidden')) anything?.removeAttribute('hidden'); else anything?.setAttribute('hidden', '')

// suggested
if (condition) {
	element.setAttribute('hidden', '');
} else {
	element.removeAttribute('hidden');
}
if (condition) element.removeAttribute('hidden'); else element.setAttribute('hidden', '');
if (!condition) element.removeAttribute('hidden'); else element.setAttribute('hidden', '');
if (condition && value) element.removeAttribute('hidden'); else element.setAttribute('hidden', '');
if (value === name) element.removeAttribute('hidden'); else element.setAttribute('hidden', '');
if (anything(), condition) element.setAttribute('hidden', ''); else element.removeAttribute('hidden');
if (condition) element.setAttribute('hidden', 'hidden'); else element.removeAttribute('hidden');
if (element.hasAttribute('hidden')) element.removeAttribute('hidden'); else element.setAttribute('hidden', 'true');
if (element.hasAttribute('hidden')) element.setAttribute('hidden', ''); else element.removeAttribute('hidden');
condition ? element.setAttribute('hidden', '') : element.removeAttribute('hidden');
const used = condition ? element.setAttribute('hidden', '') : element.removeAttribute('hidden');
const arrow = () => element.hasAttribute('a') ? element.removeAttribute('a') : element.setAttribute('a', '');
function f() {
	return(condition)? element.setAttribute('hidden', '') : element.removeAttribute('hidden');
}
if (condition) (element as Element).setAttribute('a', ''); else (element as Element).removeAttribute('a');

// reported alone
if (condition) element.setAttribute('hidden', value); else element.removeAttribute('hidden');
if (condition) anything?.setAttribute('hidden', ''); else anything?.removeAttribute('hidden');
if (condition) {
	// a
	element.setAttribute('hidden', '');
} else element.removeAttribute('hidden');

// not reported
if (condition) element.setAttribute('data-foo', ''); else element.removeAttribute('data-foo');
if (condition) element.setAttribute('DATA-foo', ''); else element.removeAttribute('DATA-foo');
if (condition) element.setAttribute('hidden', '');
if (condition) element.setAttribute('hidden', ''); else other.removeAttribute('hidden');
if (condition) element.setAttribute('hidden', ''); else element.removeAttribute('inert');
if (condition) element.setAttribute('hidden', ''); else element.setAttribute('hidden', '');
if (condition) element.setAttribute('hidden', ''); else anything?.removeAttribute('hidden');
if (condition) element['setAttribute']('hidden', ''); else element.removeAttribute('hidden');
if (condition) anything?.foo.setAttribute('hidden', ''); else anything?.foo.removeAttribute('hidden');
if (condition) anything().setAttribute('hidden', ''); else anything().removeAttribute('hidden');
if (condition) store.setAttribute('hidden', ''); else store.removeAttribute('hidden');
if (store.hasAttribute('hidden')) store.removeAttribute('hidden'); else store.setAttribute('hidden', '');
if (condition) { element.setAttribute('hidden', ''); anything(); } else element.removeAttribute('hidden');

export { arrow, f, used };
