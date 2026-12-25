interface I { a(): void }
class A implements I {
  a() {}
  public b() {}
  private c() {}
  protected d() {}
  #e() {}
  f = () => {};
  private g = () => {};
  #h = () => {};
  override i() {}
  accessor j = () => {};
  protected accessor k = () => {};
}
class B { a() {} }
