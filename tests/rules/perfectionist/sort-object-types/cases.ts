type Basic = {
  b: string;
  a: number;
};

type Kinds = {
  z(): void;
  [key: string]: any;
  y: () => void;
  'quoted-x': string;
  10: number;
  9: number;
  w?: string;
  u?(): void;
};

type Signatures = { b: 1; a: 2; (): void; d: 3; c: 4; new (): Date; f: 5; e: 6 };
type Inline = { b: string; a: number };
type InlineCommas = { b: string, a: number };
type NoSemicolons = {
  b: string
  a: number
};
type Nested = { b: { d: string; c: Array<{ f: 1; e: 2 }> }; a: string };
type Mapped = { [K in 'b' | 'a']: { d: K; c: K } };
type Union = { b: 1; a: 2 } | ({ d: 1; c: 2 });

function parameters({ b, a }: { b: string; a: string }): { y: 1; x: 2 } {
  return null! as { n: 1; m: 2 } & { y: 1; x: 2 };
}

class Members {
  field: { b: 1; a: 2 } = null!;
  method<T extends { b: 1; a: 2 }>(value: T) { return value; }
}

type Comments = {
  // of b
  b: string; // after b
  a: number; // after a
};

type Dangling = {
  b
  a: 1
};

type Sorted = { a: 1; b: 2 };
type One = { a: 1 };
type Empty = {};
