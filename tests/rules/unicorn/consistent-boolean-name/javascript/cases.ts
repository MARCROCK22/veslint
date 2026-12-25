/** @type {boolean} */
const typed = globalThis.a;
/** @type {string} */
const isTyped = globalThis.b;
/** @type {boolean | undefined} */
let maybe;
/** @type {?boolean} */
let nullable;
/** @type {() => boolean} */
const callable = globalThis.c;
/** @type {function(string): boolean} */
const closure = globalThis.d;
/** @type {Array<boolean>} */
const isArray = globalThis.e;
/** @type {*} */
const isAnything = globalThis.f;
/**
 * @param {boolean} open Some text.
 * @param {string} isTitle
 * @param {boolean} [optional]
 * @param {boolean} [withDefault=true]
 * @param {...boolean} others
 * @param {Object} options
 * @param {boolean} options.open
 */
function documented(open, isTitle, optional, withDefault, options, ...others) {
	return { open, isTitle, optional, withDefault, options, others };
}
/** @returns {boolean} */
function ready() {
	return globalThis.g;
}
/** @returns {string} */
function isReady() {
	return globalThis.h;
}
/** @returns {Promise<boolean>} */
const loaded = async () => globalThis.i;
/** @return {Promise<string>} */
const isLoaded = () => globalThis.j;
const inline = (/** @type {boolean} */ open, /** @type {string} */ isText) => [open, isText];
/** @type {(open: boolean) => void} */
const contextual = (open) => {};
class Task {
	/** @type {boolean} */
	completed = globalThis.k;
	/** @type {string} */
	isCompleted;
	/** @returns {boolean} */
	check() {
		return globalThis.l;
	}
	/** @param {boolean} on */
	toggle(on) {
		this.completed = on;
	}
}
const task = {
	/** @type {boolean} */
	completed: globalThis.m,
	/** @returns {string} */
	isTitle() {
		return globalThis.n;
	},
};
/* @type {boolean} */
const plain = globalThis.o;
// @type {boolean}
const line = globalThis.p;
/** @type {boolean} */

const separated = globalThis.q;
