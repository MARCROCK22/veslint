export function run1<T>({flag: outerFlag = true} = {}, {flag = false}: {flag?: boolean}, count = 1) {}
type Options2<T> = {value?: T | boolean; dense?: boolean}; export function run2<T>({value = true, dense = false}: Options2<T>) {}
interface Base4<Value> {value?: Value | boolean}
interface Options4<Child> extends Base4<Child> {dense?: boolean}
export function run4<Entry>({value: selected = true, dense = false}: Options4<Entry>) {}
export const run5 = other5;
export let run6 = (value = true) => {};
export const run7 = wrap7((value = true) => {});
export function run8<T>(value: T = true as T) {}
export function run9<T>(value: T | boolean = true) {}
export function run10<T>(value = true as T) {}
export function run11<T>(value: T = true as T) {}
type Options12<T> = {value?: T | boolean}; export function run12<T>({value = true}: Options12<T>) {}
interface Options13<T> {value?: T | boolean} export function run13<T>({value = true}: Options13<T>) {}
function run15<T extends {value?: boolean}>({value = true}: T) {} export {run15};
function run17<T>({value = true}: T & {value?: boolean}) {} export {run17};
type Options19<T> = T & {value?: boolean}; function run19<T>({value = true}: Options19<T>) {} export {run19};
type Options21<T> = {[key: string]: T} & {value?: boolean}; function run21<T>({value = true}: Options21<T>) {} export {run21};
interface Options23<T> {[key: string]: T | boolean | undefined; value?: boolean} function run23<T>({value = true}: Options23<T>) {} export {run23};
type Options25<T> = {[Key in keyof T]?: boolean}; function run25<T extends {value?: unknown}>({value = true}: Options25<T>) {} export {run25};
function run27<T>({value = true} = {} as {value?: T | boolean}) {} export {run27};
function run29<T>({value = true} = {}) {} export {run29};
function run31<T>({value = true}: {value?: boolean} = {}) {} export {run31};
function run33<T>({value = true}: {value?: typeof other33 | boolean}, other33?: T) {} export {run33};
function run35<T>({value = true as typeof other35}, other35?: T) {} export {run35};
function run37<T>({value = true} = {} as {value?: typeof other37}, other37?: T) {} export {run37};
function run39<T>(value = true as typeof other39, other39?: T) {} export {run39};
const run41: <T>(value?: T) => T = <U>(value: any = true) => value; export {run41};
type Callable43 = <T>(value?: T) => T; const run43: Callable43 = <U>(value: any = true) => value; export {run43};
const run45 = (<U>(value: any = true) => value) as <T>(value?: T) => T; export {run45};
type Options48<T> = T extends unknown ? T & {value?: boolean} : never; export function run48<T extends {value?: unknown}>({value = true}: Options48<T>) {}
type Options50<T> = T extends unknown ? {[Key in keyof T]?: boolean} : never; export function run50<T extends {value?: unknown}>({value = true}: Options50<T>) {}
export function run51<U>(value: any = true) { return value; }
export function run52<U>({value = true}: any) { return value; }
export function run55<T extends {value?: boolean}>(seed: T, {value = true} = seed): T { return seed; }
export function run56(value: boolean): void; export function run56(value = true) {}
export function run57(value = true) { return arguments.length; }
export function run58(value = true, next = arguments[0]) {}
export function run59(value = true, next = (() => arguments.length)()) {}
export function run60(value = true) { return (() => arguments.length)(); }
export function run61(value = true) { eval("arguments.length"); }
function target62(value = true) {} function other62(value = false) {} export const run62: typeof target62 = other62;
function target63(value = true) {} export const run63: typeof target63 = wrap63(target63);
export function run66(value = true) {}
export function run67(value = true) {}
export function run68({value = true}) {}
export function run69({["value"]: value = true}) {}
export function run70({value: first = true, value: second = false}) {}
export function run71({1: first = true, 0x1: second = false}) {}
export function run72({constructor = true}) {}
export function run73({__proto__: value = true}) {}
export function run74(value = -0) {}
export function run75(value = true) {}
function target76(value = true) {} export const run76: typeof target76 = (value = false) => {};
export function run77(value = true) {}
export function run78(value = true) {}
export const run79 = (value = true) => {};
export const run80 = function (value = true) {};
export const run81: (value: boolean) => void = (value = true) => {};
export const run82 = ((value = true) => {}) satisfies Function;
export function run83(this: void, value = true) {}
export function run86(value = true) {}
export function run87(value = true) {}
export function run88(unit = `px`, zero = -0, count = -1000n) {}
export function run89(value = null, flag = false, count = 0x10) {}
export function run90(unit = "\u0070x", text = `line\n`, count = +2) {}
export function run91({0x1: value = true}) {}
export function run92({value = true}: {value: boolean}) {}
export function run93({unit: renamed = "px", ...rest} = {unit: "other93"}) {}
export function run94(value = true) {}
function target96(value = true) {} export const run96: typeof target96 = (value = false) => {};
export function run97(first = true, next = true) {}
export function run98(value = true) {}
export function run99({value = true}: {value: boolean}, ...rest: unknown[]) {}
export function run100<T>(value = true) {}
export const run101 = <T>(value = true) => {};
export const run102 = function <T>(value = true) {};
export function run104<T>(value: T = true as T, count = 1) {}
export function run105<T>({value = true as T, dense = false}: {value?: T; dense?: boolean}) {}
type Options107<T> = {value?: T | boolean; dense?: boolean}; export function run107<T>({value = true, dense = false}: Options107<T>) {}
interface Options109<T> {value?: T | boolean; dense?: boolean} export function run109<T>({value = true, dense = false}: Options109<T>) {}
type Options112<T extends boolean> = {value?: T | boolean; dense?: boolean}; export function run112<T extends boolean>({value = true, dense = false}: Options112<T>) {}
export const run138: ((options: {value?: boolean}, ...rest: unknown[]) => void) | undefined = ({value = true}, ...rest: unknown[]) => {};
