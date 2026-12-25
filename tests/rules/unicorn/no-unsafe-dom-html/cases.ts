/* global document, Document, window, globalThis */
declare const element: Element;
declare const frame: HTMLIFrameElement;
declare const html: string;
declare const anything: any;

// reported
element.innerHTML = html;
element.innerHTML += html;
element.outerHTML = '';
frame.srcdoc = html;
element['innerHTML'] = html;
element[`innerHTML`] = html;
(element.innerHTML) = html;
[element.innerHTML] = [html];
[element.innerHTML = 'a'] = [html];
[...anything.innerHTML] = [html];
({ a: element.innerHTML } = { a: html });
({ a: element.innerHTML = 'a' } = { a: html });
for (element.innerHTML of [html]);
for (element.innerHTML in anything);
element.insertAdjacentHTML('beforeend', html);
element?.insertAdjacentHTML('beforeend', html);
element.insertAdjacentHTML?.('beforeend', html);
(element?.insertAdjacentHTML)('beforeend', html);
element['insertAdjacentHTML']('beforeend', html);
document.createRange().createContextualFragment(html);
anything.setHTMLUnsafe(html);
frame.setAttribute('srcdoc', html);
frame.setAttribute('SRCDOC', html);
frame?.setAttribute(`srcdoc`, html);
document.write(html);
document.writeln(html, html);
window.document.write(html);
globalThis.document.write(html);
document?.write(html);
document['write'](html);
anything(Document.parseHTMLUnsafe(html));
const { write } = document;
write(html);

// not reported
element.innerHTML;
anything(element.innerHTML);
element.innerHTML++;
({ a: element.innerHTML });
[element.innerHTML];
[element.innerHTML[0]] = html;
element.textContent = html;
anything.innerHTML.foo = html;
element.insertAdjacentHTML;
element.insertAdjacentText('beforeend', html);
frame.setAttribute('src', html);
frame.setAttribute('srcdoc');
frame.setAttribute(html, html);
insertAdjacentHTML('beforeend', html);
document.write;
anything.document.write(html);
function f(document: any) {
	document.write(html);
}

declare function insertAdjacentHTML(position: string, html: string): void;
export { f };
