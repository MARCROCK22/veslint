interface Groups {
  a?: string;
  b: string;
  c(): void;
  d?(): void;
  e: () => void;
  f: (() => void) | (() => string);
  g: (() => void) | string;
  h: {
    b: 1;
    a: 2;
  };
  [key: string]: unknown;
  i?: () => void;
  j?:
    | string
    | number;
}
