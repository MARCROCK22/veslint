// The decorators of a method belong to its TypeScript node, with a comment in between too.
declare const dec: any;
class Commented {
  @dec
  // between
  line() {
    return Promise.resolve(1);
  }
  @dec /* one */ @dec /* two */
  block(): Promise<void> {
    return Promise.resolve();
  }
  /* before */ @dec
  /**
   * After the decorator.
   */
  static documented() {
    return Promise.resolve('text');
  }
  @dec
  // between
  async already() {
    return 1;
  }
  field = 1; // not a decorator's
  // alone
  alone() {
    return Promise.resolve(2);
  }
}
void Commented;
