declare const input: HTMLInputElement;
declare const button: HTMLButtonElement | null;
declare const media: HTMLAudioElement | HTMLVideoElement;
declare const generic: HTMLElement;
declare const div: HTMLDivElement;
declare const anything: any;
declare const mixedInput: HTMLInputElement | { setAttribute(name: string, value: string): void };
type Field = HTMLInputElement | HTMLTextAreaElement | undefined;
declare const field: Field;
const no = false;

// removed
input.setAttribute('disabled', 'false');
input.setAttribute('disabled', false as never);
input.setAttribute("DISABLED", "FALSE");
input.setAttribute('disabled', no as never);
input.setAttribute('disabled', 'false',);
input['setAttribute']('disabled', 'false');
input?.setAttribute('disabled', 'false');
input.setAttribute?.('disabled', 'false');
button!.setAttribute('disabled', 'false');
button?.setAttribute('disabled', 'false');
input.setAttribute('disabled', ('false'));

// emptied
input.setAttribute('checked', 'true');
input.setAttribute('checked', true as never);
input.setAttribute('checked', 1 as never);
input.setAttribute('checked', null as never);
input.setAttribute('checked', undefined as never);
input.setAttribute('checked', 'disabled');
media.setAttribute('loop', 'yes');
field!.setAttribute('readonly', 'true');
div.setAttribute('inert', 'true');
div.setAttribute('itemscope', 'a');
(anything as HTMLInputElement).setAttribute('required', 'true');
(<Field>anything)!.setAttribute('required', 'true');

// from the document
document.createElement('input').setAttribute('disabled', 'true');
document.createElement('INPUT').setAttribute('disabled', 'true');
document.createElementNS('http://www.w3.org/1999/xhtml', 'input').setAttribute('disabled', 'true');
document.querySelector('input')!.setAttribute('disabled', 'true');
document.querySelector('input.a#b')!.setAttribute('disabled', 'true');
document.querySelector(' input ')!.setAttribute('disabled', 'true');
document.querySelector('in\\70ut')!.setAttribute('disabled', 'true');
window.document.createElement('video').setAttribute('autoplay', 'true');
const created = document.createElement('select');
created.setAttribute('multiple', 'false');
let changed = document.createElement('select');
changed.setAttribute('multiple', 'false');
const documentAlias = document;
documentAlias.createElement('details').setAttribute('open', 'true');

// reported alone
input.setAttribute('disabled', /* a */ 'false');
input.setAttribute('disabled', 'false' /* a */);
input.setAttribute('disabled' /* a */, 'false');

// not reported
input.setAttribute('disabled', '');
input.setAttribute('disabled', 'disabled');
input.setAttribute('disabled', 'DISABLED');
input.setAttribute('disabled', anything);
input.setAttribute('disabled', {} as never);
input.setAttribute('open', 'true');
input.setAttribute('foo', 'true');
input.setAttribute('hidden', 'until-found');
input.setAttribute(anything, 'true');
input.setAttribute('disabled');
input.setAttribute('disabled', 'true', 'a');
div.setAttribute('disabled', 'true');
media.setAttribute('playsinline', 'true');
generic.setAttribute('disabled', 'true');
generic.setAttribute('inert', 'true');
anything.setAttribute('disabled', 'true');
mixedInput.setAttribute('disabled', 'true');
document.querySelector('input[a]')!.setAttribute('disabled', 'true');
document.querySelector('a input')!.setAttribute('disabled', 'true');
document.querySelector('input, select')!.setAttribute('disabled', 'true');
document.querySelector('.input')!.setAttribute('disabled', 'true');
document.querySelector('input:checked')!.setAttribute('disabled', 'true');
document.querySelector('script')!.setAttribute('async', 'true');
document.querySelector('')!.setAttribute('inert', 'true');
document.createElement('my-input').setAttribute('inert', 'true');
document.createElementNS('http://www.w3.org/2000/svg', 'input').setAttribute('disabled', 'true');
generic.querySelector('input')!.setAttribute('disabled', 'true');
setAttribute('disabled', 'true');
function f(document: Document) {
	document.createElement('input').setAttribute('disabled', 'true');
}
class HTMLSelectElementLike extends HTMLSelectElement {}
declare const like: HTMLSelectElementLike;
like.setAttribute('disabled', 'true');

declare function setAttribute(name: string, value: string): void;
export { f };
