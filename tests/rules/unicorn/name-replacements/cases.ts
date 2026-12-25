import err from './values';
import * as utils from './values';
import { cb } from './values';
import { plain as btn } from './values';
import { cb as cb2, err as myErr, type Opts } from './values';
import type { Opts as Opts2 } from './values';
import fs, { existsSync as existsDir } from 'node:fs';
import * as pkg from 'node:fs';
declare const log: (...values: unknown[]) => void;

// One replacement (a fix), and several (suggestions).
const errCb = 1;
let ErrCb = errCb;
const ERR_CB = 1, ERR = 2, errcb = 3;
const e = 1, res = 2, req = 3, i = 4, j = 5, idx = 6, prop = 7, props = 8, dev = 9, doc = 10, ref = 11, args = 12, params = 13, env = 14;
const resE = 1, reqResE = 2, eResDocDocDoc = 3, e_at_start = 4, end_with_e = 5, $err = 6, _err = 7, __err__ = 8, err$ = 9, err1 = 10, errÉ = 11, éErr = 12;
const retVal = 1, tmpStr = 2, setTimeoutId = 3, i18n = 4, l10n = 5, e2e = 6;
const getInitialProps = 1, defaultProps = 2, propTypes = 3, devDependencies = 4, getServerSideProps = 5;
const constructor1 = 1, fooClass = 1, proto = 3, lit = 4;
log(errCb, ErrCb, { errCb }, { errCb: errCb }, `${errCb}`, errCb!, errCb as number, ERR_CB, ERR, errcb, resE, e, [e], { e });
ErrCb++;
({ ErrCb } = { ErrCb: 1 });
log(res, req, i, j, idx, prop, props, dev, doc, ref, args, params, env, reqResE, eResDocDocDoc, e_at_start, end_with_e, $err, _err, __err__, err$, err1, errÉ, éErr);
log(retVal, tmpStr, setTimeoutId, i18n, l10n, e2e, getInitialProps, defaultProps, propTypes, devDependencies, getServerSideProps, constructor1, fooClass, proto, lit);

// Functions, parameters, classes, types.
function errFn(cb: () => void, { opts, src: src2 }: { opts: number; src: number }, ...args: string[]) {
	cb();
	log(opts, src2, args);
}
const run = (acc = 1, [cur] = [1], { msg = 1 } = {}, { el: el1 = 1 } = {}) => acc + cur + msg + el1;
class BtnErr { err = 1; #err = 2; static cb() { return new BtnErr().#err; } get val() { return this.err; } constructor(private pwd: string, public num = 1, len = 2) { this.pwd = pwd; log(len); } }
class SubBtn extends BtnErr { override err = 2; }
const Expression = class PkgBtn { x = PkgBtn; };
interface ErrOpts { msg: string; cb(err: number): void; new (el: number): ErrOpts; [idx: string]: any }
type Cb<Val> = (msg: Val) => ErrOpts;
type Ctor = new (err: Error) => ErrOpts;
enum ErrKind { err = 1, Btn, other = err }
namespace Pkg { export const btn = 1; log(btn); }
declare module 'some-pkg' { export const btn: string; }
declare function getErr(err: number): void;
declare let ctx: string;
abstract class A { abstract err: string; abstract cb(err: string): void; accessor num = 1; }
function isErr(err: unknown): err is string { return typeof err === 'string'; }
type Mapped = { [Dir in 'a' | 'b']: Dir }; type Inferred<T> = T extends (infer Val)[] ? Val : never;
log(errFn, run, SubBtn, Expression, Pkg.btn, ErrKind.err, getErr, ctx, A, isErr);
let c: Cb<number>, m: Mapped, k: Inferred<string[]>, l: Ctor;

/**
 * @param {Error} err The error.
 */
function documented(err: Error, e: Error) { log(err, e); }
/** @param {Error} err The error. */
const documentedArrow = (err: Error) => log(err);
/** No parameter. */
function commented(err: Error) { log(err); }
// @param err
function lined(err: Error) { log(err); }
/** @param err */

function away(err: Error) { log(err); }
/** @param err */


function further(err: Error) { log(err); }
class Documented {
	/** @param err */
	method(err: Error) { log(err); }
	/** @param err */
	@decorated decoratedMethod(err: Error) { log(err); }
	/** @param err */
	field = (err: Error) => { log(err); };
	/** @param err */ static other(err: Error, cb = (err: Error) => err) { log(err, cb); }
}
declare const decorated: any;
/** @param err */
export const exported = function (err: Error) { log(err); };
/** @param err */
export default (err: Error) => { log(err); };
/** @param err */
type Documents = (err: Error) => void;
interface DocumentedInterface {
	/** @param err */
	(err: Error): void;
	/** @param err */
	method(err: Error): void;
	/** @param err */
	property: (err: Error) => void;
}
const documentedObject = {
	/** @param err */
	method(err: Error) { log(err); },
	/** @param err */
	property: (err: Error) => log(err),
	other: /** @param err */ (err: Error) => log(err),
};
let assigned: unknown;
/** @param err */
assigned = (err: Error) => log(err);
log(/** @param err */ (err: Error) => log(err));
log(documented, documentedArrow, commented, lined, away, further, Documented, documentedObject, assigned);

// Names that are taken.
{
	const error = 1, err = 2;
	log(error, err);
	const errCb = 1, errorCb = 2, errorCallback = 3;
	log(errCb, errorCb, errorCallback);
	const btn = 1;
	{ const button = 2; log(btn, button); }
	{ const button = 2; log(button); }
	const e = 1, event = 2, error_ = 3;
	log(e, event, error_);
}
function two(err: number) { { const err = 1; log(err); } return err; }
function three() { const errCb = 1, ErrCb = 2, errCb_ = 3; return [errCb, ErrCb, errCb_]; }
for (const idx of [1]) log(idx);
for (let i = 0; i < 1; i++) log(i);
for (var dir in {}) log(dir);
try {} catch (err) { log(err); }
errLabel: for (;;) break errLabel;
var repeated = 1, src = 1; var src = 2;
const cls = 1, pkgs = 2, arr = 3; { const cls_ = 1; log(cls_); }

// Properties are not checked by default.
const object = { err: 1, errCb, cb() {}, get val() { return 1; }, 'msg': 1, ['errCb']: 1 };
log(object.err, object['msg'], cls, pkgs, arr);
object.err = 2;
const { err: err2, errCb: errCb2, val, msg: { length: len } } = object as any;
log(err2, errCb2, val, len);

export { errCb, retVal as retVal2 };
export const btnErr = 1;
export function errHandler() {}
export class Btn {}
export type Msg = string;
export { cb as cb3 } from './values';
export * as pkgErr from './values';
log(err, utils, cb, btn, cb2, myErr, fs, existsDir, pkg);
let p: Opts, q: Opts2, d: Documents, f: DocumentedInterface;
// eslint-disable-next-line unicorn/name-replacements
const dest = 1;
log(typeof unknownErr, globalThis.err);
declare const unknownErr: unknown;
declare global { interface Window { err: string } const globalErr: string; }
