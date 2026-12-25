declare const call: any;
export function flat() {
  call();
  call();
  call();
}
export function blocks() {
  if (call) {
    call();
  } else call();
  for (;;) {
    call();
    { ; }
  }
  switch (call) {
    case 1:
      call();
      call();
    case 2: {
      call();
    }
  }
  try { call(); } catch { call(); } finally { call(); }
}
export const outer = () => {
  const inner = function () {
    call();
    call();
    call();
    call();
  };
  inner();
};
export class Members {
  static {
    call();
    call();
    call();
    if (call) {
      call();
      call();
    }
    const inside = () => { call(); call(); call(); };
  }
  field = () => { call(); call(); call(); };
  constructor(private a: number) { call(); call(); call(); }
  get value() { call(); call(); return 1; }
  static async *all() { call(); call(); call(); }
  overload(a: string): void;
  overload(a: unknown) { call(); call(); type T = string; interface I {} enum E {} }
  method() {
    class Local {
      static { call(); call(); call(); }
      method() { call(); }
    }
    call();
  }
}
export namespace Space {
  call();
  call();
  call();
  export function inside() { 'use strict'; call(); call(); }
}
declare function ambient(): void;
export default function () { call(); call(); call(); }
{
  call();
  call();
  call();
}
