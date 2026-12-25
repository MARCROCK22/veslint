declare const require: any, x: any;
var a, b; var c = 1; var d; var e = 1, f = 2;
let g, h; let i = 1; let j; let k = 1, l;
const m = 1; const n = 2, o = 3;
const p = 1
const q = 2
let r
let s, t
var u = require('u'); var v = require('v'), w = 1; var y = require('y'); var z = require('z'), z1 = require('z1');
const u2 = require('u'); const v2 = require('v'), w2 = 1; const y2 = 1; const z2 = require('z').z, z3 = require;
declare let aa: number; declare let ab: number, ac: number; let ad: number; declare let ae: number;
declare var af: number, ag: number; var ah: number; declare var ai: string
declare var aj: string
export let ba = 1; export let bb = 2, bc = 3, bd; export const be = 1, bf = 2; export declare let bg: number, bh: number;
let ca = 1,cb = 2, cc = 3,
	cd = 4,
	// a comment
	ce, /* a comment */ cf, // at the end
	cg /* before */, ch,/* tight */ci
	, cj, ck
	,
	cl;
var da = [1, 2], db = { a, b }, dc = (1, 2), dd = function () { var a; var b = 1; let c; let d; const e = 1; const f = 2; }, de = () => { var a, b; };
for (var ea = 0, eb = 1; ea < eb; ea++) { var ec; let ed = 1; let ee = 2; const ef = 1, eg = 2; }
for (let fa = 0, fb; ; ) { break; } for (let fc; ; ) break;
for (var ga in x) { var gb; } for (var gc of x); for (let gd in x) {} for (const ge of x) { const gf = 1; } for (let gg of x) let_;
if (x) var ha, hb; if (x) { var hc; let hd; let he; } else var hf = 1, hg = 2; while (x) var hh, hi;
switch (x) { case 1: let ia; let ib; var ic, id; break; default: let ie = 1, ig = 2; const ih = 1; const ii = 2; }
{ let ja; let jb; { let jc; let jd = 1; var je; } let jf; }
{ const ka = 1; x(); const kb = 2; const kc = 3; }
label: { let la; var lb; } try { let lc; let ld; } catch { let le; let lf; } finally { var lg; }
class M { static { var a; var b; let c, d; let e = 1; const f = 1, g = 2; { let h; let i; } } static { var a = 1, b; } method() { var a; var b; let c; let d; } p = () => { let a; let b; }; get q() { let a, b; return a; } }
function n1() { var a; if (a) { var b; } function inner() { var c; var d; } var e = 1; return () => { var f; var g = 1; }; }
{ using oa = x; using ob = x, oc = x; await using od = x; await using oe = x; await using of1 = x, og = x; using oh = x; }
await using pa = x; await using pb = x, pc = x; using pd = x, pe = x;
using pf = x;
const { qa, qb } = x, [qc] = x; const { qd } = x; let { qe } = x, qf; let [qg] = x; let qh
;let qi; ;let qj
/* before */ let /* inside */ qk; let ql // after
let qm; /* between */ let qn, qo; // end
let qp!: number, qq: string = 'a', qr: Array<number> = []; let qs = <any>1, qt = x<string, number>, qu;
namespace N { let a; let b; const c = 1, d = 2; var e; var f = 1; export let g; export let h, i; }
declare namespace D { let a: number; let b: number, c: number; const d: number; const e: number; }
declare global { var ra: number; var rb: number, rc: number; }
export {}; var sa; var sb
var sc, sd