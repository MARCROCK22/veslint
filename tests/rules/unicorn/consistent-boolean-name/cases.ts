import { type Flag, flag as importedFlag, helper } from './values';
import { ref, computed } from './vue';

declare const progress: number;
declare const value: unknown;
declare const text: string;

// Variables.
const completed = true;
const isCompleted = true;
const is_ready = false;
const IS_READY = true;
const island = 'a';
const DONE = true;
const done_already = progress === 100;
const $enabled = !value;
const _hidden = Boolean(value);
const hasCompleted = progress === 100;
const hasName = 'Sindre';
const isCount = 1, areItems = [true], wereTemplates = `a`, doesObject = {}, didFunction = () => 'a';
const isClass = class {}, isNew = new Map(), canRegexp = /a/, willBigint = 1n, shouldNull = null, wasUndefined = undefined;
const allowed = value === null || value !== undefined;
const both = progress > 1 && text === 'a';
const mixed = progress > 1 && text;
const isMixed = progress > 1 || text;
const chosen = progress > 1 ? true : false;
const isChosen = progress > 1 ? 'a' : 'b';
const nullish = (value as boolean | undefined) ?? false;
const sequence = (helper(), true);
const inside = 'a' in { a: 1 }, instance = value instanceof Map;
const asserted = value as boolean;
const satisfied = true satisfies boolean;
const removed = delete (value as { a?: 1 }).a;
const nonNull = (value as boolean | null)!;
const literal: true = true;
const optional: boolean | undefined = undefined;
const isOptional: string | undefined = undefined;
const isUnknown = value;
const isAny: any = 'a';
let changed = false;
changed = true;
let isChanged = false;
isChanged = progress > 1;
let lateBoolean;
lateBoolean = true;
let isLate;
isLate = 'a';
let isNever: string;
var redeclared = true;
var redeclared = false;
let { destructured } = { destructured: true };
let [isElement] = ['a'];
export const exported = true;
export { completed as isDone };
declare const ambient: boolean;
declare const isAmbient: string;
const items = [1, 2];
const found = items.includes(1), some = items.some((item) => item > 1), isFound = items.find((item) => item > 1);
const matches = /a/.test(text), starts = text.startsWith('a'), isIndex = text.indexOf('a');
const numberCheck = Number.isInteger(progress), isParsed = Number.parseInt(text);
const copied = completed, isCopied = hasName;
const fromFlag: Flag = importedFlag, fromImport = importedFlag, isFromHelper = helper();

// The name that is free.
function collision() {
	const isActive = 1;
	const active = true;
	return active && isActive;
}
function shadow(isTaken: boolean) {
	const taken = true;
	if (taken) {
		const isTaken = 1;
		return { taken, isTaken };
	}
	return isTaken;
}
function shorthand() {
	const visible = true;
	return { visible, other: visible };
}

// Parameters.
function download(showProgress = false, shouldShow = false, isLabel = 'a') {}
function typed(showProgress: boolean, hasTitle: string, isMaybe?: boolean, maybe?: boolean) {}
function rest(...areNames: string[]) {}
const arrow = (open: boolean) => open;
const callback = (open: boolean, isOpen: () => boolean, opener: () => boolean) => isOpen();
function overload(open: boolean): void;
function overload(open: string): void;
function overload(open: unknown) {}
type Callback = (open: boolean, isText: string, _: boolean) => void;
type Constructor = new (open: boolean) => object;
interface Callable { (open: boolean): void; new (hasText: string): object; method(open: boolean): void }
declare function ambientFunction(open: boolean): void;
function assigned(open: boolean) {
	open = false;
	return open;
}
function objects({ open, isText }: { open: boolean; isText: string }) {}
/** @param {boolean} documented */
function documentedParameter(documented) {
	return documented;
}

// Functions.
function ready() {
	return true;
}
function isTitle() {
	return 'Unicorn';
}
function hasNothing() {}
function isGuard(v: unknown): v is string {
	return typeof v === 'string';
}
function guard(v: unknown): v is string {
	return typeof v === 'string';
}
function asserts(v: unknown): asserts v is string {}
async function loaded() {
	return true;
}
async function isLoaded() {
	return true;
}
async function isLoadedText() {
	return 'a';
}
function promised(): Promise<boolean> {
	return Promise.resolve(true);
}
function isPromised(): Promise<string> {
	return Promise.resolve('a');
}
function promiseLike(): PromiseLike<boolean> {
	return Promise.resolve(true);
}
function* generated() {
	return true;
}
function* isGenerated() {
	yield 1;
}
function branches(v: number) {
	if (v > 1) return true;
	return false;
}
function isBranches(v: number) {
	if (v > 1) return true;
	return 'a';
}
function recursive(v: number): boolean {
	return v > 1 ? recursive(v - 1) : true;
}
const expression = function () {
	return true;
};
const named = function inner() {
	return true;
};
const arrowBoolean = () => progress > 1;
const isArrow = () => 'a';
const typedCallable: () => boolean = () => true;
const isTypedCallable: () => string = () => 'a';
function useReady() {
	return true;
}
function useIsReady() {
	return true;
}
function useIsText() {
	return 'a';
}
const useFlag = () => true;
export function exportedFunction() {
	return true;
}
export default function defaultFunction() {
	return true;
}

// React references.
declare function useRef<T>(initial: T): { current: T };
declare const React: { useRef<T>(initial: T): { current: T } };
const isMountedRef = useRef(false), hasConsentReference = React.useRef(true);
const isMounted = useRef(false), mountedRef = useRef(false), isTextRef = useRef('a');
let isChangedRef = useRef(false);
isChangedRef = useRef(true);

// Vue references.
const isBranch = ref(false), hasDepartment = computed(() => progress > 1), isText = ref('a');
const branch = ref(false), isComputedText = computed(() => 'a');
const isBlock = computed(() => {
	return progress > 1;
});
let isReassigned = ref(false);
isReassigned = ref(true);

// Types.
type Id<T> = T;
type Nested<T> = Id<Id<T>>;
interface Checks { (v: string): boolean }
interface Extended extends Checks {}
type Union = 'a' | boolean;
type Conditional<T> = T extends string ? boolean : never;
enum Direction { Up, Down }
const aliased: Nested<boolean> = true, isAliased: Nested<string> = 'a';
const checks: Checks = () => true, isChecks: Checks = () => true, extended: Extended = () => true;
const union: Union = true, isUnion: Union = 'a';
const conditional: Conditional<'a'> = true, isDirection = Direction.Up, isDirectionType: Direction = Direction.Down;
function generic<T extends boolean>(flagged: T, isFlagged: T) {}
function genericText<T extends string, U>(isFlagged: T, isOther: U) {}
const isIntersection: { a: 1 } & { b: 2 } = { a: 1, b: 2 }, isArray: boolean[] = [], areArray: readonly boolean[] = [];
const isRecord: Record<string, boolean> = {}, isTuple: [boolean] = [true];

// What is not looked at.
class isKlass {}
import isEqual from './equal';
try {
} catch (isError) {}
for (const isItem of ['a']) {
}
for (const flagged of [true, false]) {
}
for (let going = true; going; going = false) {
}
class Task {
	completed = true;
	hasText = 'a';
	isTitle() {
		return 'a';
	}
	ready() {
		return true;
	}
	constructor(public visible: boolean, private readonly hasLabel: string, plain: boolean) {}
	set flagged(on: boolean) {}
	private check(on: boolean) {}
}
const task = { completed: true, isTitle: 'a', isMethod() { return 'a'; }, ready() { return true; } };
namespace Space {
	export const flagged = true;
	const local = true;
}
// eslint-disable-next-line unicorn/consistent-boolean-name
const disabled = true;
