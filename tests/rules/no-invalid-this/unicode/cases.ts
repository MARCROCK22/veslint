// `/^[\s*]*@this/mu`: `@this` after white space and asterisks alone in its line.
/* é@this */ export const a = function () { return this; };
/* @this */ export const b = function () { return this; };
/* *﻿*　@this */ export const c = function () { return this; };
/* é @this */ export const d = function () { return this; };
/* é  *@this */ export const e = function () { return this; };
/* é
 @this */ export const f = function () { return this; };
/* 😀@this */ export const g = function () { return this; };
/* x@this
   * @this */ export const h = function () { return this; };
/* x@this @this */ export const i = function () { return this; };
/*@this@this*/ export const j = function () { return this; };
