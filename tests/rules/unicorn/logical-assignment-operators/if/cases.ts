declare let a: any, b: any, c: any, ñ: any;
declare const box: any;
if (!a) a = b;
if (!a) {
  a = b;
}
if (!a) { a = b }
if (!(a)) (a) = b;
if (!Boolean(a)) a = b;
if (!a) a /* keep */ = b;
if (!a) {
  // keep
  a = b;
}
if (!ñ) ñ = '😀 = ||';
if (!box.x) box.x = b;
if (!box.x) { box.x = b }
if (!box['=']) box['='] = b;
if (!box.x.y) box.x.y = b;
if (!box[a = 1]) box[a = 1] = b;
if (!box[c].d) box[c].d = '||';
if (a) a = b;
if (!!a) a = b;
if (a == null) a = b;
if (a === null || a === undefined) a = b;
if (box.x === null || box.x === undefined) box.x = b;
if (!a) a = b; else c = b;
if (!a) a += b;
if (!a) c = b;
if (!a) { a = b; c = b; }
label: if (!a) a = b;
if (b) if (!a) a = b;
let text = b
if (!a) a = b
c = 1
if (!a) (a = b)
class K {
  #x: any;
  read() {
    if (!this.#x) this.#x = b;
    if (!this.#x) {
      this.#x = b
    }
    return this.#x;
  }
}
