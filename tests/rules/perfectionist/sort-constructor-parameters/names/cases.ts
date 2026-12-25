declare const A: any, B: any;
declare class Base { constructor(...args: unknown[]); }

class Plain {
  constructor(c: string, a: number, B: boolean) {}
}
class Properties extends Base {
  constructor(private readonly b: string, public a: number, protected override c: number, d = 1) {
    super();
  }
}
class Optional {
  constructor(c: string, b?: string, a?: string) {}
}
class OptionalProperties {
  constructor(private c: string, private b?: string, private a?: string, ...rest: string[]) {}
}
class Defaults {
  constructor(b = 1, a = b, d = () => c, c = 2) {}
}
class Patterns {
  constructor({ z, y }: { z: 1; y: 2 }, [x, w] = [1, 2], v: string) {}
}
class Decorated {
  constructor(
    // b
    @B() b: string,
    /* a */ @A @B private a: string, // after a
    zz: string,
    // eslint-disable-next-line perfectionist/sort-constructor-parameters
    d: string,
    c: string,
  ) {}
}
class Overloaded {
  constructor(b: string, a: string);
  constructor(b: string, a: string, c?: string) {}
}
declare class Ambient {
  constructor(b: string, a: string);
}
class NotConstructors {
  method(b: string, a: string) {}
  constructor(one: string) {}
}
abstract class Expression {
  static inner = class { constructor(b: string, a: string) {} };
  constructor(b: string, a: string) {}
}
