/* global document, window, globalThis, self, global */
declare const object: any;
document.cookie = 'a=b';
document.cookie += 'a=b';
document['cookie'] = 'a=b';
document[`cookie`] = 'a=b';
document?.cookie;
document!.cookie = 'a=b';
(document as any).cookie = 'a=b';
(document).cookie = 'a=b';
(document.cookie) = 'a=b';
(document.cookie as any) = 'a=b';
window.document.cookie = 'a=b';
globalThis.document.cookie = 'a=b';
self.document.cookie = 'a=b';
object.document.cookie = 'a=b';
const { cookie } = document;
const a = document;
a.cookie = 'a=b';
const b = window.document, c = b;
c.cookie = 'a=b';
const { document: d } = window;
d.cookie = 'a=b';
[document.cookie] = ['a=b'];
({ a: document.cookie } = object);
document.cookie++;
const e = (document.cookie = document.cookie + 'a');
function f(document: any) {
  document.cookie = 'a=b';
}
