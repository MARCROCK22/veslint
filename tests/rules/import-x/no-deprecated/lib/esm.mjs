/**
 * @deprecated use another one
 */
export function old() {}

/** Fine. */
export function fine() {}

/**
 * @deprecated
 */
export const bare = 1;

/**
 * Something.
 * @param {string} a
 * @deprecated on two
 *   lines
 * @returns {number}
 */
export class Klass {}

/** @deprecated the default */
export default function main() {}

/** @deprecated both */
export const one = 1, two = 2;

// @deprecated not a doc comment
export const line = 1;

/** @deprecated a local one */
const local = 1;
export { local, local as renamed };

export * as deep from './deep.mjs';
