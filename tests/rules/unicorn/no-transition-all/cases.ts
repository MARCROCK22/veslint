export {};

declare const element: HTMLElement;
declare const maybe: HTMLElement | null;
declare const own: { transition: string; setProperty(name: string, value: string): void };
declare const either: CSSStyleDeclaration | { transition: string };
declare const nullable: CSSStyleDeclaration | undefined;
declare const priority: string;
declare const rest: string[];

element.style.transition = 'all';
element.style.transition = 'opacity 1s, all 2s ease-in';
element.style['transition'] = 'all';
element.style.transitionProperty = 'ALL';
element.style.transition = `all`;
element.style.transition = ('all 1s' as string)!;
(element.style as CSSStyleDeclaration).transition = 'all';
nullable!.transition = 'all';
getComputedStyle(element).transition = 'all';

// Not `all`, or not known
element.style.transition = 'opacity 1s';
element.style.transition = 'allow 1s';
element.style.transition = 'var(--all)';
element.style.transition = 'cubic(all) 1s';
element.style.transition = '"all" 1s';
element.style.transition = '/* all */ opacity';
element.style.transition = '\\61 ll 1s';
element.style.transition = 'a\\6c l';
element.style.transition = 'all; color: red';
element.style.transition = 'all } a {';
element.style.transition = '';
element.style.transition = `all ${1}s`;
element.style.transition += 'all';
element.style.color = 'all';

// Not a style of the DOM
own.transition = 'all';
own.setProperty('transition', 'all');
either.transition = 'all';

element.style.setProperty('transition', 'all');
element.style.setProperty('Transition-Property', 'all, opacity');
element.style.setProperty('transition', 'all', 'important');
element.style.setProperty('transition', 'all', '');
element.style.setProperty('transition', 'all', undefined);
element.style.setProperty('transition', 'all', priority);
element.style.setProperty(`transition`, `all`);
maybe?.style.setProperty('transition', 'all 1s');
element.style.setProperty('transition', 'all', 'wrong');
element.style.setProperty('transition', 'all', 1 as never);
element.style.setProperty('transition-delay', 'all');
element.style.setProperty('transition');
element.style.setProperty(...(rest as [string, string]));
element.style.setProperty('transition', 'all', ...rest);
element.style.removeProperty('transition');
