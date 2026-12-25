declare const element: Element;
declare const id: string;

// fixed
element.querySelector(`#${id}`);
element.querySelector(`.${id} .${id}`);
element.querySelector(`${id}`);
element.querySelector(`[id="${id}"]`);
element.querySelector(`#${(id, id)}`);

// not reported
element.querySelector(`#${CSS.escape(id)}`);
element.querySelector('#' + id);
element.querySelector(`#id`);
export {};
