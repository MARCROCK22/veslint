declare function dec(...args: unknown[]): any;

export class Specific {
  private static readonly d1 = 1;
  private static d2 = 2;
  private e = 3;
  static f = 4;
  g = 5;
  h?: number;
  private i?: number;
  static j = () => 6;
  k = function () { return 7; };
  accessor l = 8;
  static accessor m = 9;
  async n() {}
  static async o() {}
  @dec p() {}
  @dec async q() {}
  @dec static async r() {}
  s() {}
  static { Specific.f; }
}

export class Sorted {
  z() {}
  a = 1;
  b = () => 2;
  static c = 3;
  private d = 4;
  private static e = 5;
  private static readonly f = 6;
  @dec g() {}
  async h() {}
}
