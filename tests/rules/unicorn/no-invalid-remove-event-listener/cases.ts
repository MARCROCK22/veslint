declare const element: HTMLElement & {bind: any};
declare const handler: () => void;

// Reported
element.removeEventListener('click', () => {});
element.removeEventListener('click', async () => {}, true);
element.removeEventListener('click', event => event);
element.removeEventListener('click', function () {});
element.removeEventListener('click', function name() {});
element.removeEventListener('click', async function* name<T>(event: T) {} as any, {});
element.removeEventListener('click', async function* name<T>(event: T) {}, {});
element.removeEventListener('click', handler.bind(element));
element.removeEventListener('click', handler['bind'](element));
element.removeEventListener('click', handler[`bind`](element));
element.removeEventListener('click', handler['bi' + 'nd'](element));
element.removeEventListener('click', (handler.bind)(element));
element.removeEventListener('click', ((/* => */ event: Event): (() => void) => () => {}) );
element?.removeEventListener('click', handler.bind(element));
element.removeEventListener('é𝒳', handler.bind(element));

// Not reported
element.removeEventListener('click', handler);
element.removeEventListener('click', handler?.bind(element));
element.removeEventListener('click', handler.bind?.(element));
element.removeEventListener('click', handler.bind!(element));
element.removeEventListener('click', handler.bind(element) as any);
element.removeEventListener('click', element.bind);
element.removeEventListener('click', handler.call(element));
element.removeEventListener('click', handler());
element.removeEventListener?.('click', () => {});
element['removeEventListener']('click', () => {});
element.removeEventListener(() => {});
element.removeEventListener(...['click'] as const, () => {});
element.removeEventListener('click', ...[() => {}] as const);
element.addEventListener('click', () => {});
removeEventListener('click', () => {});
