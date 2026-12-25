declare const element: HTMLElement;
declare const maybe: HTMLElement | undefined;
declare const map: Map<string, string>;
declare const anything: any;
declare let value: any;

// fixed
element.dataset.unicorn = '🦄';
element.dataset.fooBar = (value, 'a');
element.dataset["fooBar"] = 'a';
element.dataset[`foo:bar`] = 'a';
element.dataset['ñU'] = 'a';
(value ? element : anything).dataset.a = 'b' /* kept */;
element.dataset.a = (/* kept */ 'b');
delete element.dataset.unicorn;
delete element.dataset["fooBar"];
delete maybe?.dataset.unicorn;
value = 1
delete (value || element).dataset.unicorn;
'unicorn' in element.dataset;
if ("fooBar" in element.dataset) value = 1;
value = !('a' in maybe?.dataset);
Object.hasOwn(element.dataset, 'fooBar');
Object.hasOwn(element.dataset, "a:b");
element.dataset.hasOwnProperty('fooBar');
(anything as HTMLElement).dataset.hasOwnProperty(`fooBar`);

// suggested
element.dataset.unicorn;
element.dataset['fooBar'].length;
maybe?.dataset.unicorn;
value = (value || element).dataset.fooBar;
new element.dataset.Foo();
new (element.dataset.Foo)();
foo(element.dataset.a);
element.dataset['a' + 'B'];
{
	const {unicorn} = element.dataset;
	const {fooBar: bar, other} = element.dataset;
	const {a}: DOMStringMap = foo(element).dataset;
	let {b, c: d} = element.dataset;
}
{
	const data = element.dataset;
	foo(data.unicorn, data.fooBar);
	new data.Foo();
	foo(data["a:b"]);
}
{
	const data = element.dataset
	;[data.a].map(foo);
}
{
	foo(1)
	const data = element.dataset
	;(data.a);
}

// reported alone
value = element.dataset.unicorn = '🦄';
element.dataset /* comment */ .unicorn = '🦄';
value = delete element.dataset.unicorn;
element.dataset /* comment */ .unicorn;
'unicorn' /* comment */ in element.dataset;
{
	const {} = element.dataset;
	const {a = 'b'} = element.dataset;
	const {b, ...rest} = element.dataset;
	const {'fooBar': c} = element.dataset;
	const {d, e} = foo(element).dataset;
	const {f} = element.dataset, g = 1;
	const {h /* comment */} = element.dataset;
	const unused = element.dataset;
}
for (const {a} = element.dataset; ;) break;
for (const data = element.dataset; data.a;) break;
export const {exported} = element.dataset;
export const exportedData = element.dataset;
{
	const data = element.dataset;
	foo(data);
	foo(data.a);
}
{
	const data = element.dataset;
	data.a = 'b';
}
{
	const data = element.dataset;
	data.toString();
}
{
	const data = element.dataset;
	foo(data.a(), data?.b);
}
{
	let data = element.dataset;
	foo(data.a);
}
{
	const data = element.dataset, other = 1;
	foo(data.a);
}
{
	const data = foo(element).dataset;
	foo(data.a);
}
{
	let current = element;
	const data = current.dataset;
	current = anything;
	foo(data.a);
}
{
	const data = element.dataset;
	{
		const element = 1;
		foo(data.a, element);
	}
}
{
	const data = element.dataset;
	foo(data /* comment */ .a);
}

// not reported
element.dataset;
element.dataset.toString;
element.dataset.constructor = value;
element.dataset['foo-bar'];
element.dataset['foo bar'];
element.dataset[''];
element.dataset[value];
element.dataset[`${value}`];
element.dataset[(foo(1), 'a')];
element.dataset?.unicorn;
element.dataset.unicorn();
element.dataset.unicorn?.();
element.dataset.unicorn``;
element.dataset.unicorn++;
element.dataset.unicorn += 'a';
[element.dataset.unicorn] = ['a'];
({a: element.dataset.unicorn} = {a: 'b'});
'foo-bar' in element.dataset;
value in element.dataset;
'toString' in element.dataset;
Object.hasOwn(element.dataset, value);
Object.hasOwn?.(element.dataset, 'a');
map.dataset.unicorn;
[].dataset.unicorn;
element.getAttribute('data-unicorn');
{
	const {[value]: a} = element.dataset;
	const {toString} = element.dataset;
	const {'foo-bar': b} = element.dataset;
	const {c} = map.dataset;
	const [d] = element.dataset;
}

declare function foo(...values: any[]): any;
