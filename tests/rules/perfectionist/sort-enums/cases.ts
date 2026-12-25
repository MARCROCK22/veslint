enum Names {
  c = 'c',
  a = 'a',
  B = 'b',
  'quoted-a' = 'q',
}

enum Numeric {
  a = 10,
  b = 9,
  c = 1 << 2,
  d = -5,
  e = +2,
  f = ~7,
  g = (3 * 4) % 5,
  h = 2 ** 3 | 1,
  i = 6 & 3 ^ 1,
  j = 7 / 2 - 1,
  k = -16 >> 2,
}

enum NotAllInitialized {
  b = 1,
  a,
}

enum Dependencies {
  b = 1,
  a = b,
  d = 'x'.length,
  c = Dependencies.d,
  f = Dependencies['e'],
  e = 4,
}

enum Strings {
  z = `t`,
  y = Strings.z,
  A = 'l' + 'm',
}

declare enum Ambient { b = 1, a = 0 }
const enum Constant { b = 'b', /* a */ a = 'a' }

enum Comments {
  // b
  b = 'b',
  /** a */
  a = 'a', // after a
  zz = 'zz',
  // eslint-disable-next-line perfectionist/sort-enums
  zero = 'zero',
  d = 'd',
  c = 'c',
}

enum One { a = 1 }
enum None {}
