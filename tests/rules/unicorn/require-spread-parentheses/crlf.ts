declare const a: string[] | undefined;
declare function fn(...all: unknown[]): void;
fn(...
  // ñ 😀
  a ??
    []);
