interface Lines {
  b(): void;

  a: string;
  d: string;

  c: string;
  [key: string]: unknown;

  [key: number]: unknown;
}
interface Fine {
  a: string;

  b(): void;
}
