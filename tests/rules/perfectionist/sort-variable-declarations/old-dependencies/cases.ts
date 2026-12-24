declare function use(...args: unknown[]): number;
const second = 1, first = second;
const useIt = use(first2), first2 = () => 1;
const later = () => earlier, earlier = 1;
const called = (() => { return inner; })(), blocky = (() => inner)(), inner = 1;
const e1 = d1 ? 1 : 2, d1 = 2;
const obj = { [keyName]: 1, v: keyValue }, keyName = 'k', keyValue = 3;
const tpl = `${sub}`, sub = 's';
const cast = base as number, base = 2 as unknown;
