declare const element: Element;
declare const other: Element;
declare const condition: boolean;
declare const name: string;
declare const anything: any;

// fixed
if (condition) {
	element.classList.add('a');
} else {
	element.classList.remove('a');
}
if (condition) element.classList.remove('a'); else element.classList.add('a');
if (!condition) element.classList.remove('a'); else element.classList.add('a');
if (condition || name) element.classList.remove(name); else element.classList.add(name);
if (anything(), condition) element.classList.add('a'); else element.classList.remove('a');
if (element.classList.contains('a')) element.classList.remove('a'); else element.classList.add('a');
if (!element.classList.contains('a')) element.classList.add('a'); else element.classList.remove('a');
if (element.classList.contains('a')) element.classList.add('a'); else element.classList.remove('a');
if (element.classList.contains('b')) element.classList.remove('a'); else element.classList.add('a');
if (anything?.classList.contains('a')) anything.classList.remove('a'); else anything.classList.add('a');
if (condition) anything?.classList.add('a'); else anything.classList.remove('a');
condition ? element.classList.add('a') : element.classList.remove('a');
element.classList[condition ? 'add' : 'remove']('a');
element.classList[condition ? 'remove' : 'add']('a');
element.classList[element.classList.contains('a') ? 'remove' : 'add']('a');
element.classList[condition ? 'add' : 'remove']((name));
element.classList[(condition ? `add` : "remove")]('a',);
anything
if (condition) (element as Element).classList.add('a'); else (element as Element).classList.remove('a')

// suggested
const used = condition ? element.classList.add('a') : element.classList.remove('a');
const arrow = () => condition ? element.classList.add('a') : element.classList.remove('a');
const usedCall = element.classList[condition ? 'add' : 'remove']('a');
function f() {
	return(condition)? element.classList.add('a') : element.classList.remove('a');
}

// reported alone
if (condition) {
	// a
	element.classList.add('a');
} else element.classList.remove('a');
condition ? element.classList.add('a') : /* a */ element.classList.remove('a');
element.classList[/* a */ condition ? 'add' : 'remove']('a');
element.classList[condition ? 'add' : 'remove'](/* a */ 'a');

// not reported
if (condition) element.classList.add('a');
if (condition) element.classList.add('a'); else element.classList.add('a');
if (condition) element.classList.add('a'); else element.classList.remove('b');
if (condition) element.classList.add('a'); else other.classList.remove('a');
if (condition) element.classList.add('a', 'b'); else element.classList.remove('a', 'b');
if (condition) element.classList?.add('a'); else element.classList?.remove('a');
if (condition) element['classList'].add('a'); else element['classList'].remove('a');
if (condition) element.classList['add']('a'); else element.classList['remove']('a');
if (condition) { element.classList.add('a'); anything(); } else element.classList.remove('a');
element.classList[condition ? 'add' : 'remove']('a', 'b');
element.classList[condition ? 'add' : 'toggle']('a');
element.classList?.[condition ? 'add' : 'remove']('a');
anything[condition ? 'add' : 'remove']('a');
element.classList[condition ? 'add' : 'remove'];
element.classList[anything ? (condition ? 'add' : 'remove') : 'add']('a');

export { arrow, f, used, usedCall };
