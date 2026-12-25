declare const A: any, B: any, C: any, ns: any, aa: any;

@B
@A
class Plain {}

@C() @B @A() class Inline {
  @B() @A prop = 1;
  @ns.C @ns.B static other = 2;
  @B @A accessor field = 3;
  @B @A get got() { return 1; }
  @B @A method(@B @A one: string, @C @B @A two = 1, @B @A ...rest: string[]) {}
  constructor(@B @A plain: string, @B @A private hidden: number, @B @A public withDefault = 1) {}
  @B
  // a
  @A()
  commented(): void {}
  @C
  // eslint-disable-next-line perfectionist/sort-decorators
  @B
  @A
  disabled(): void {}
}

/**
 * Of the class
 */
@B
@A
export class Documented {}

export default @B @A class {}
const expression = @B @A class {};
abstract class Abstract {
  @B @A abstract member: string;
  @B @A abstract accessor auto: number;
}
export { expression, Inline, Plain, Abstract };
@(aa.b.c) @(aa['b']) @(B) class Parens {}
