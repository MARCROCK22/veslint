declare const element: Element;
declare const name: string;
declare const anything: any;

// fixed
element.classList.add('.a');
element.classList.add('.a', '.b', 'c');
element.classList.remove('.a', ...anything, '.b');
element.classList.contains('.a');
element.classList.toggle('.a', '.b' as never);
element.classList.replace('.a', '.b');
element.classList.add(`.a`);
element.classList.add('.a' as string);
element.classList.add(('.a'));
element?.classList.add('.a');
element.classList?.add('.a');
element.classList.add?.('.a');
element.classList.add(/* a */ '.a' /* b */);
element.classList.add(`.${name}`);
element.classList.add('.-a_1');
document.getElementById('#a');
document.getElementById(`#${name}`);
document.getElementsByClassName('.a');
element.getElementsByClassName('.a')[0];

// reported alone
element.classList.add('#a');
element.classList.add('.a b');
element.classList.add('.a.b');
element.classList.add('.');
element.classList.add('.1');
element.classList.add('.ñ');
element.classList.add('\u002ea');
element.classList.add(`.a${name}`);
element.classList.add(`.${name}a`);
element.classList.add(`.${name}${name}`);
document.getElementById('.a');
document.getElementsByClassName('#a');
document.getElementsByClassName('.a .b');

// not reported
element.classList.add('a');
element.classList.add('');
element.classList.add(' .a');
element.classList.add(name);
element.classList.add('.' + name);
element.classList.add(`${name}.a`);
element.classList.add(...['.a']);
element.classList.replace(...anything, '.a');
element.classList.replace('a', 'b', '.c' as never);
element.classList.item('.a' as never);
element['classList'].add('.a');
element.classList['add']('.a');
anything.add('.a');
[].classList.add('.a');
document.getElementById('#a', 'b' as never);
document.getElementById(anything ? '#a' : '#b');
document.querySelector('#a');
getElementById('#a');

declare function getElementById(id: string): void;
export {};
