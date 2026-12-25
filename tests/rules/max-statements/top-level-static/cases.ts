declare const call: any;
export class Only {
  static {
    const inner = () => { call(); call(); };
  }
  method() { call(); call(); }
}
