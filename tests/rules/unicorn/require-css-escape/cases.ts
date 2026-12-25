declare const element: Element;
declare const id: string;
declare const anything: any;

// fixed
element.querySelector(`[id="${id}"]`);
element.querySelectorAll(`[id=${id}]`);
element.closest(`a[${id}]`);
element.matches(`[${id}=${id}]`);
document.querySelector(`#a [id="${id}"] b`);
document.querySelector(`.${id}[id="${id}"]`);
element?.querySelector(`[id="${id}"]`);
element.querySelector?.(`[id="${id}"]`);
element.querySelector(`[id="${id}"]`, anything);
element.querySelector(`[id="${/* a */ id /* b */}"]`);
element.querySelector(`[id="${(id)}"]`);
element.querySelector(`[id="${(id, id)}"]`);
element.querySelector(`[id="${id + 'a'}"]`);
element.querySelector(`[id="${CSS?.escape(id)}"]`);
element.querySelector(`[id="${CSS.escape(id) + id}"]`);
element.querySelector(`[id="${`[id="${id}"]`}"]`);
element.querySelector(`[a][id="${id}"]`);
element.querySelector(`[
	id="${id}"
]`);

// not reported
element.querySelector(`#${id}`);
element.querySelector(`.${id}`);
element.querySelector(`[id] ${id}`);
element.querySelector(`[id="${id}"`);
element.querySelector(`${id}]`);
element.querySelector(`[id="${CSS.escape(id)}"]`);
element.querySelector(`[id="a"]`);
element.querySelector('[id="' + id + '"]');
element.querySelector(id);
element.querySelector(`[id="${id}"]` as string);
element['querySelector'](`[id="${id}"]`);
element.foo(`[id="${id}"]`);
element.querySelector(anything`[id="${id}"]`);
[].matches(`[id="${id}"]`);
matches(`[id="${id}"]`);

declare function matches(selector: string): void;
export {};
