declare const other: any;
const object = { err: 1, cb() {}, get val() { return 1; }, 'msg': 1, ['btn']: 1, [other.err]: 1, __proto__: null, e: 1, errCb: 2, resE: 3 };
object.err = 2;
object.err += 2;
object.err++;
other.a.cb = object.err;
other.cb();
other.cb.x = 1;
({ a: other.el } = other);
[other.el] = other;
other?.el;
delete other.el;
this.err = 1;
const { btn, msg: message } = other;
class CheckBtn { err = 1; #err = 2; static cb() {} get val() { return this.#err; } constructor(private pwd: string, public num = 1) {} set val(value) {} static { this.cb(); } e = 1; }
abstract class A { abstract err: string; abstract cb(): void; accessor num = 1; declare str: string; }
interface ErrOpts { msg: string; cb(err: number): void; readonly len?: string }
type T = { msg: string; cb(): void };
enum ErrKind { err = 1, 'btn' = 2 }
const data = { btn, err: other as ErrOpts };
export { data as btn, message, CheckBtn, A, ErrKind };
export { data as e };
export { err } from '../values';
export * as pkg from '../values';
let t: T;
