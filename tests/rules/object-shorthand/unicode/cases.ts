// The white space of JavaScript is more than the one of ASCII (U+00A0, U+2003, U+FEFF, U+3000).
declare const é: number;
declare const x: number;
export const a = { é: é };
export const b = { x: /* * @type {x} */ x };
export const c = { x: /* x */ x };
export const d = { x: /*﻿ * {x} */ x };
export const e = { x: function () {} };
export const f = { é: async function * () {} };
export const g = { É: function () {}, Ǆ: function () {} };
