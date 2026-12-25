type A = 1;
export type One =
  | { a: string }
  | A;
export type Two = {
  a: 'ñ 😀';
} | A
