declare const element: HTMLElement;
declare const maybe: HTMLElement | undefined;
declare const anything: any;
declare let value: any;

// fixed
value = element.innerHTML;
element.innerHTML.length;
maybe?.innerHTML;
maybe?.innerHTML.trim();
value = `${element /* ñ */ . /* 🦄 */ innerHTML}`;
value = (element.innerHTML);
value = element.innerHTML!;
value = element.innerHTML as string;
new anything.innerHTML.Foo();
new (anything.innerHTML.Foo)();
new anything.a.innerHTML.b.Foo(1);

// reported alone
anything.innerHTML();
anything.innerHTML?.();
new anything.innerHTML();
anything.innerHTML``;
(anything.innerHTML as any)();
(anything?.innerHTML)();

// not reported
element.innerHTML = '<b></b>';
element.innerHTML += '<b></b>';
element.innerHTML++;
delete anything.innerHTML;
[element.innerHTML] = ['a'];
({a: element.innerHTML} = {a: 'b'});
({innerHTML: value} = element);
element['innerHTML'];
element.outerHTML;
innerHTML;

declare const innerHTML: string;
