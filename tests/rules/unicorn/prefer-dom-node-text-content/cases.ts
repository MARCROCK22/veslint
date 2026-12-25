declare const element: HTMLElement;
declare const maybe: HTMLElement | undefined;
declare const map: Map<string, string>;
declare const custom: { innerText: string };
declare const anything: any;
declare let innerText: string;
declare let textContent: string;

// suggested
element.innerText;
element.innerText = 'ñ';
maybe?.innerText;
element /* a */ . /* b */ innerText.length;
element.innerText();
custom.innerText;
(anything as Element).innerText;
{
	const {innerText} = element;
	const {innerText: text} = element;
	const {innerText = 'default'} = element;
	const {innerText: other = 'default'} = element;
	const {style: {}, innerText: last} = element;
	const {body: {innerText: inner}} = document;
}
({innerText} = element);
({innerText: textContent} = element);
[{innerText}] = [element];
for (const {innerText} of [element]) innerText;
for ({innerText} of [element]) innerText;
function f({innerText}: HTMLElement, {innerText: b} = element) {
	return innerText + b;
}
const g = ({innerText}: any) => innerText;

// not reported
innerText;
element['innerText'];
anything[innerText];
element.textContent;
({innerText});
({innerText: element});
({innerText() {}});
map.innerText;
[].innerText;
'text'.innerText;
{
	const {['innerText']: text} = element;
	const {[innerText]: b} = anything;
	const {'innerText': c} = element;
	const {textContent: innerText} = element;
	const {innerText: d} = map;
	const {innerText: e} = [1];
	const [innerText2] = [innerText];
}
({innerText} = map);
class Custom {
	innerText = '';
	text() {
		return this.innerText;
	}
}
export { Custom, f, g };
