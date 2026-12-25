declare const call: any;
export function comments() {
  // alone

  const x = 1; // after
  /* before */ const y = 2;
  /* two
  lines */ const z = 3; /* and

  more */
  /* a */ /* b */
  /* a
  b */ /* c
  d */
  return `
    // text

    ${x + /* c */ y}
  `;
}
(function () {
  call();

  // c
})();
(() => {
  call();

  // c
})();
(async () => {
  call();
})?.();
new (function () {
  call();
  call();
} as any)();
call(function () {
  call();

  call();
});
export class Members {
  @call
  // between
  method(
    a: number,

    b: number,
  ) {
    call(a, b);
  }
  @call()
  field = () => {
    call();

    // c
  };
  static
  get
  value() {
    return 1;
  }
  constructor(
    private readonly a: number,
  ) {
    // c
  }
  overload(
    a: string,
    b?: number,
    c?: number,
  ): void;
  overload(a: unknown) {}
}
export const object = {
  'a key': function (
  ) {
    call();
  },
  [
    call()
  ]() {
    return 1;
  },
  get
  value() {
    return 1;
  },
  arrow:

    () => 1,
};
export const expression = (
  a: number,
) =>
  // c

  a;
