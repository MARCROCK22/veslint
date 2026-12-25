// The decorators of a method belong to its TypeScript node, with a comment in between too.
declare const dec: any;
class Base {
  line(): void {}
  block(): void {}
  plain(): void {}
  other(): number {
    return 1;
  }
}
class Commented extends Base {
  @dec
  // between
  async line(): Promise<void> {}
  @dec /* one */ @dec /* two */
  async block(): Promise<void> {}
  // alone
  async plain(): Promise<void> {}
  @dec
  // between
  other(): number {
    return 2;
  }
}
void Commented;
