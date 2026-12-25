import type { StorageItem as Renamed } from './values';
interface StorageItem<Base, Return = Base | undefined> {
	get(): Promise<Return>;
	has(): Promise<boolean>;
}
interface Ref<T> {
	value: T;
}
interface ShallowRef<T> extends Ref<T> {
	readonly shallow: true;
}
declare class Box<T> {
	content?: T | null;
}
declare function useStorage<T>(initial: T): ShallowRef<T>;
declare function item<T>(): StorageItem<T>;

declare const isUnicorn: StorageItem<unknown, boolean>;
declare const isUnicornText: StorageItem<unknown, string>;
declare const unicorn: StorageItem<boolean>;
declare const isRenamed: Renamed<boolean>;
declare const isRenamedText: Renamed<string>;
declare const isRef: Ref<boolean>, isRefText: Ref<string>, isShallow: ShallowRef<boolean>, shallow: ShallowRef<boolean>;
declare const isEither: Ref<boolean> | Ref<string>, isNullable: Ref<boolean> | undefined, isBoth: Ref<boolean> & { a: 1 };
declare const isBox: Box<boolean>, isBoxText: Box<string>, isBoxes: Box<boolean>[];
const isDark = useStorage(false), isName = useStorage('a'), dark = useStorage(true);
const isItem = item<boolean>(), isItemText = item<string>();
let isChanged = useStorage(false);
isChanged = useStorage(true);
function parameter(isDark: Ref<boolean>, isText: Ref<string>, dark: Ref<boolean>) {}
function reassigned(isDark: Ref<boolean>) {
	isDark = useStorage(true);
}
function constrained<T extends Ref<boolean>, U extends Ref<string>>(isDark: T, isText: U) {}
class Holder {
	isDark = useStorage(false);
	constructor(public isRef: Ref<boolean>) {}
}
function isWrapped() {
	return useStorage(false);
}
