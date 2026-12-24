interface Basic {
  b: string;
  a: number;
}

interface Kinds extends Basic {
  z(): void;
  [key: string]: any;
  y: () => void;
  'quoted-x': string;
  10: number;
  9: number;
  [Symbol.iterator](): Iterator<string>;
  readonly w?: string;
  get v(): number;
  set v(value: number);
  u?(): void;
}

interface Signatures {
  b: 1;
  a: 2;
  (arg: string): void;
  d: 3;
  c: 4;
  new (arg: string): Signatures;
  f: 5;
  e: 6;
}

interface Inline { b: string; a: number }
interface InlineCommas { b: string, a: number, }
interface NoSemicolons {
  b: string
  a: number
  // the last one
}

interface Comments {
  /** b */
  b: string; // after b
  /* before a */ a: number; // after a

  // of c
  // in two lines
  c: boolean;
  B: 1; // same name but the case
}

interface Nested {
  b: { d: string; c: { f: 1; e: 2 } };
  a: string;
}

interface Disabled {
  c: 1;
  // eslint-disable-next-line
  b: 2;
  a: 3;
}

interface Sorted { a: 1; b: 2 }
interface One { a: 1 }
interface Empty {}

declare module 'm' {
  export interface É<T> {
    ñ: T;
    é: T;
    e: T;
    '😀': T;
    n: T;
  }
}

export default interface Exported {
  [b: number]: string;
  [a: string]: string;
}

// Members TypeScript parses with errors of its checker only.
interface NotTyped {
  c: string;
  [b, a]: string;
  [...rest]: number;
  [e?]: string;
  a: 1;
}
