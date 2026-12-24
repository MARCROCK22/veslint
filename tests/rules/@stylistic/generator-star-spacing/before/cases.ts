function* before() {}
function *after() {}
function * both() {}
function*neither() {}
function  *  wide() {}
function /* c */ * /* d */ commented() {}
function/***/*star() {}
async function* asyncBefore() {}
async function *asyncAfter() {}
async function*asyncNone() {}
export default function* () {}
const anonymous = function* () {}
const anonymous2 = function *() {}
const anonymous3 = function*() {}
const anonymous4 = function * () {}
const typed = function*<T>(x: T): Generator<T> { yield x }
const typed2 = function *<T>(x: T): Generator<T> { yield x }
function*
newline() {}
function
*newline2() {}
const o = {
  * a() {},
  *b() {},
  *  c() {},
  async *d() {},
  async* e() {},
  async * f() {},
  async*g() {},
  *[Symbol.iterator]() {},
  * ['x' + 1]() {},
  *'quoted'() {},
  * 1() {},
  h: function* () {},
  i: function *() {},
  j: async function*named() {},
  *
  k() {},
}
class K {
  *a() {}
  * b() {}
  static *c() {}
  static* d() {}
  static * e() {}
  static async *f() {}
  static async* g() {}
  public *h<T>(x: T) {}
  private* i() {}
  protected * j() {}
  *#k() {}
  * #l() {}
  ; *m() {}
  x = function*() {}
  @dec *n() {}
  @dec() * o() {}
  *[Symbol.iterator]() {}
  static *[Symbol.asyncIterator]() {}
  *'q'() {}
}
declare function dec(...args: any[]): any
const plain = function () {}
