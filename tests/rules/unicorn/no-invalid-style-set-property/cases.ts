export {};

declare const element: HTMLElement;
declare const maybe: HTMLElement | null;
declare const style: CSSStyleDeclaration;
declare const own: { setProperty(name: string, value: string, priority?: string): void };
declare const box: { style: { setProperty(name: string, value: string, priority?: string): void } };
declare const unknown: any;
declare const name: string;
declare const rest: [string];
const camel = 'fontSize';
const red = 'red !important';

element.style.setProperty('backgroundColor', 'red');
element.style.setProperty("backgroundColor", 'red');
element.style.setProperty(`backgroundColor`, 'red');
element.style.setProperty(camel, '1px');
element.style.setProperty(('fontSize' as string)!, '1px');
element.style.setProperty('cssFloat', 'left');
element.style.setProperty('webkitTransform', 'none');
element.style.setProperty('WebkitLineClamp', '2');
element.style.setProperty('msTransform', 'none');
element.style.setProperty('MozAppearance', 'none');
element.style.setProperty('notAProperty', '1px');
element.style.setProperty('COLOR', 'red');
element.style.setProperty('Color', 'red');
element.style.setProperty('float', 'left');
element.style.setProperty('--backgroundColor', 'red');
element.style.setProperty('background-color', 'red');
element.style.setProperty(name, 'red');
maybe?.style.setProperty('backgroundColor', 'red');
maybe?.style?.setProperty?.('backgroundColor', 'red');

// The value
element.style.setProperty('color', 'red !important');
element.style.setProperty('color', 'red ! IMPORTANT ');
element.style.setProperty('color', 'red!important');
element.style.setProperty('color', 'red /* a */ !important');
element.style.setProperty('color', 'red !/* a */important');
element.style.setProperty('color', 'red !important /* a */');
element.style.setProperty('color', 'red !important blue');
element.style.setProperty('color', 'red !important !important');
element.style.setProperty('color', '!important');
element.style.setProperty('color', 'red !\\69mportant');
element.style.setProperty('content', '"!important"');
element.style.setProperty('color', 'var(--a, !important)');
element.style.setProperty('color', 'url(a!important)');
element.style.setProperty('color', 'red !imp');
element.style.setProperty('color', red);
element.style.setProperty('color', `red !important`,);
element.style.setProperty('color', 'red !important', '');
element.style.setProperty('color', 'red !important', undefined);
element.style.setProperty('color', 'red !important', 'important');
element.style.setProperty('color', 'red !important', name);
element.style.setProperty('color', 'red !important', 'wrong');
element.style.setProperty('color', 'it\'s "x" !important');
element.style.setProperty('backgroundColor', 'red !important', '!important');

// The priority
element.style.setProperty('color', 'red', '!important');
element.style.setProperty('color', 'red', ' important ');
element.style.setProperty('color', 'red', 'Important');
element.style.setProperty('color', 'red', 'high');
element.style.setProperty('color', 'red', true as never);
element.style.setProperty('color', 'red', 1 as never);
element.style.setProperty('color', 'red', null as never);
element.style.setProperty('color', 'red', {} as never);
element.style.setProperty('color', '', 'high');
element.style.setProperty('color', null, 'high');
element.style.setProperty('color', name, 'high');
element.style.setProperty('color', 1 as never, 'high');

// The receiver
style.setProperty('backgroundColor', 'red');
own.setProperty('backgroundColor', 'red');
box.style.setProperty('backgroundColor', 'red');
unknown.setProperty('backgroundColor', 'red');
unknown.style.setProperty('backgroundColor', 'red');
unknown['style'].setProperty('backgroundColor', 'red');
({ setProperty(..._: string[]) {} }).setProperty('backgroundColor', 'red');

element.style.setProperty(...(['backgroundColor', 'red'] as const));
element.style.setProperty('backgroundColor', 'red', ...rest);

// An array is no style
declare const texts: string[] & { setProperty(name: string, value: string): void };
declare const list: string[];
(unknown as string[]).setProperty('backgroundColor', 'red');
(list as any as readonly string[]).setProperty('backgroundColor', 'red');
list.setProperty('backgroundColor', 'red');
texts.setProperty('backgroundColor', 'red');
(unknown as CSSStyleDeclaration | string[]).setProperty('backgroundColor', 'red');
