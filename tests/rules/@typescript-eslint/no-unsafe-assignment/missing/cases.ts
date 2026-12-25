// A property that does not exist, on a type that is being resolved: the object of an options API reads
// `this` in its own methods. Its type is `any` for TypeScript 6 where the error is reported while the
// type of the object is computed, and its error type elsewhere.
export default {
  data() {
    return { a: this.foo.bar, b: this.$slots.foo(), c: this.data.d.e };
  },
  computed: {
    x() { return this.bar.length; },
    y: function () { return this.y.z.w; },
    z: () => undeclared.a.b,
    get v() { return this.missing.v; },
  },
  watch: { async w() { return (await this.missing).w; }, *g() { yield this.missing.g; } },
  methods: {
    m() {
      const { a, b } = this;
      return [a.a, b.b, ...this.items.list];
    },
    n() { return this.m().length + this.missing.n; },
  },
};
export const inferred = {
  value: 1,
  get double() { return this.value * 2; },
  bad() { return this.nothing.a; },
  worse() { return this.bad().b; },
  nested: { up() { return this.value.c; } },
};
const annotated: { a: number; m(): unknown } = { a: 1, m() { return this.b.c; } };
class Klass {
  a = 1;
  b = this.missing.a;
  m() { return this.missing.b; }
  static s() { return this.missing.c; }
}
function plain() { return this.a.b; }
const [first, ...others] = 1;
for (const item of 2) item.a;
for (const { a } of undeclared) a.b;
const spread = [...3];
void [annotated, Klass, plain, first.a, others[0].b, spread[0].c, undeclared.a, undeclared.a.b];
declare function use<T>(value: T): T;
use({ m() { return this.gone.a; } }).m().b;
use(function () { return this.a.b; });
const later = { first: () => later.missing.a, second() { return later.first().b; } };
export const holder = {
  a() { const one = this.gone; const { two } = this; const [three] = this.gone; return { two, three, four: this.gone, ...this.gone }; },
  b() { let five; five = this.gone; const six: number[] = [...this.gone]; return [five, six]; },
};
