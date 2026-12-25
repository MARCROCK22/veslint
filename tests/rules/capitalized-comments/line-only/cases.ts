#!/usr/bin/env node shebang
// lowercase
// Uppercase
//lowercase without a space
/* lowercase block */
/* Uppercase block */
/** lowercase documentation */
/**
 * lowercase in lines
 * @param a the parameter
 */
/** Uppercase documentation */
/***** lowercase with asterisks */ /* * * lowercase apart */
//
/**/
/* */
/***/
//     ﻿ lowercase after spaces
// 1 number first
// - lowercase after a dash
// "quoted"
// _underscored
// $dollar
// éa accent
// Éa accent
// ßa sharp
// ŉa apostrophe
// ﬁ ligature
// ǆ digraph
// ǅ titlecase
// ǰ caron
// ΐ dialytika
// İ dotted
// ı dotless
// 𐐨 deseret lowercase
// 𐐀 deseret uppercase
// 𝒜 mathematical
// ꭰ cherokee
// ა georgian
// Ა georgian
// 中文
// ª ordinal
// ⓐ circled
// ⅰ numeral
// ́a combining
// 😀 emoji
// eslint-something
// eslint is ignored
// eslinted too
/* eslint-something */
/* eslint no-alert: 0 */
/* global a, b */
/* globals c */
// global without more
// globalsd not one
/* exported d */
/* jshint a: true */
/* jslint a: true */
// jslint
/* istanbul ignore next */
// istanbul
// jscs:disable
// jscsa
// https://example.com
// http://
// ftp://a
//   custom-protocol://a.b
// not https://example.com
// a:b://c
// pattern is ignored
//   pattern after spaces
/* * pattern after an asterisk */
// ignored Pattern
const a = 1; // lowercase after code
const b = /* inline lowercase */ 2;
const c = /* Inline uppercase */ 3; /* lowercase at the end */
/* lowercase at the start */ const d = 4;
const e = /* lowercase over
two lines */ 5;
const f = [ /* first */ /* second */ 1, /* Third */ 2 /* fourth */ ];
function g(/* nothing */) { /* only */ }
const h = `${/* in a template */ 1} // not a comment`, i = /\/\/ not a comment/;
// first of some
// second of some
/* third of some */
// Fourth

// after a blank line
interface J { /* in an interface */ a: /* in a type */ string; // after a member
}
/* two */ /* comments */ class K { // in a class
	/* before a member */ a = 1; /* after a member */
}
// @ts-check
// TODO: todo
// todo: todo
type L = /* union */ | 1 /* one */ | /* two */ 2;
// after a carriage return
/* lowercase
 * in windows */
/*
 lowercase after a separator*/
// lowercase // second line
/* the last one */