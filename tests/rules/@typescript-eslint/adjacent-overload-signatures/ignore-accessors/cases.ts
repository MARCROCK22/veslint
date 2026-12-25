// Getters and setters do not count as overloads, wherever they are.
class Accessors {
  get value(): string { return ''; }
  other() {}
  set value(v: string) {}
  static get value(): string { return ''; }
  method(): void;
  get between(): number { return 1; }
  method(a?: string): void {}
  method2() {}
  accessor field = 1;
  set between(v: number) {}
}
interface Signatures {
  get a(): string;
  b(): void;
  set a(v: string);
  b(x: string): void;
  a(): string;
  c: string;
  a(x: string): string;
}
type Literal = { get a(): string; b: number; set a(v: string); c(): void; d: string; c(x: number): void };
abstract class Abstract {
  abstract get x(): number;
  abstract y(): void;
  abstract set x(v: number);
  abstract y(z: number): void;
  abstract z(): void;
  abstract y(z: string): void;
}
export { Accessors, Abstract };
export type { Signatures, Literal };
