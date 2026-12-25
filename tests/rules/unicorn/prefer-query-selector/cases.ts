declare const element: HTMLElement;
declare const id: string;
declare const anything: any;

// document: fixed without a scope
document.getElementById('foo');
document.getElementById("foo");
document.getElementById(`foo`);
document.getElementsByClassName('foo');
document.getElementsByClassName(' foo  bar ');
document.getElementsByClassName(`foo bar`);
document.getElementsByTagName('foo');
document.getElementsByTagName('*');
document.getElementsByName('foo');
document.getElementsByName("foo");
document.getElementsByName(`foo`);
window.document.getElementById('foo');
globalThis.document.getElementById('foo');
document.getElementById(null as never);
document.getElementById('foo' as string);
document /* a */ . /* b */ getElementById(/* c */ 'foo' /* d */);

// an element: with :scope
element.getElementsByClassName('foo');
element.getElementsByTagName("li");
element.getElementsByTagName(`li`);
anything.getElementById('foo');
anything.getElementsByName('foo');
(element as HTMLElement).getElementsByClassName('foo bar');

// the first element
document.getElementsByClassName('foo')[0];
document.getElementsByClassName('foo')[1];
document.getElementsByClassName('foo')[0].textContent;
(document.getElementsByClassName('foo'))[0];
document.getElementsByClassName('foo').item(0);
document.getElementsByClassName('foo').item(1);
element.getElementsByTagName('li')[0];
anything.getElementsByTagName('li').at(0);
anything.getElementsByTagName('li')?.at(0);
anything.getElementsByTagName('li')?.[0];
document.getElementsByClassName('foo')/* a */[0];
document.getElementsByClassName('foo')[/* a */ 0];
anything.getElementsByClassName('foo')[0] = 1;
delete anything.getElementsByClassName('foo')[0];

// reported alone
document.getElementById(id);
document.getElementById('a' + id);
document.getElementById(`a${id}`);
document.getElementById(`${id}`);
document.getElementById('');
document.getElementById(' ');
document.getElementById('a.b');
document.getElementById('1a');
document.getElementById('-a');
document.getElementById('--a');
document.getElementById('ñ');
document.getElementById('a b');
document.getElementById('a\u0062');
document.getElementsByClassName('a:b c');
document.getElementsByClassName('a b:c');
document.getElementsByTagName('svg:a');
document.getElementsByName('a"b');
document.getElementsByName('a\nb');
document.getElementsByName('a\\b');
document.getElementsByName('a\u0062');
document.getElementsByName(`a
b`);
document.getElementsByName('a.b');
document.getElementsByName('ñ é');
anything.foo.getElementById('foo');

// not reported
document.getElementById;
document.getElementById();
document.getElementById('foo', 'bar');
document.getElementById(...anything);
document['getElementById']('foo');
document?.getElementById('foo');
document.getElementById?.('foo');
document.querySelector('#foo');
getElementById('foo');
[].getElementById('foo');
document.getElementsByClassName('\ud83d a');
document.getElementById('\ud83d');

declare function getElementById(id: string): void;
export {};
