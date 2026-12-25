// The computed key of an accessor property has the name `${key.value}`: 'undefined' for what is no
// identifier and no literal.
const key = 'key';
const place = { inner: 'inner' } as const;
export class Accessors {
  accessor [Symbol.dispose] = 1;
  accessor [key] = 1;
  accessor [place.inner] = 1;
  accessor ['quoted-name'] = 1;
  accessor [`template`] = 1;
  accessor [1] = 1;
  accessor [('parenthesized')] = 1;
  accessor 'plain-name' = 1;
  accessor plain = 1;
  accessor Fine = 1;
  static accessor [Symbol.iterator] = 1;
}
