// The decorators of a method belong to its TypeScript node, with a comment in between too.
declare const dec: any;
class Base {
  line(): void {}
  block(): void {}
  plain(): void {}
}
class Commented extends Base {
  @dec
  // between
  line(): number {
    return 1;
  }
  @dec /* one */ @dec /* two */
  async block() {}
  // alone
  plain() {
    return 'text';
  }
}
// TypeScript parses a static `constructor` as a constructor, which has no name.
class Named {
  constructor() {}
  static constructor(): void {}
}
class Statics extends Named {
  static constructor() {
    return 1;
  }
  static 'constructor'() {
    return 2;
  }
  static *constructor() {
    yield 3;
  }
}
void [Commented, Statics];
