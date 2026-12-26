// The words are sorted by their upper case, where U+00DF is SS and U+0149 is two characters.
export const all = [
  /^(?:ß|st)$/u, /^(?:st|ß)$/u, /^(?:ß|sr)$/u, /^(?:sr|ß)$/u,
  /^(?:ŉ|n)$/u, /^(?:n|ŉ)$/u, /^(?:ʽn|ŉ)$/u, /^(?:ŉ|ʽn)$/u,
  /^(?:É|é|e)$/u, /^(?:e|é|É)$/u, /^(?:é|É|f)$/u,
  /^(?:Ǆ|ǅ|ǆ)$/u, /^(?:ǆ|ǅ|Ǆ)$/u,
  /^(?:ﬁ|fj|fh)$/u, /^(?:fh|ﬁ|fj)$/u,
  /^(?:𐐨|𐐀)$/u, /^(?:𐐀|𐐨)$/u,
  /^(?:ı|i|I|İ)$/u, /^(?:ς|σ|Σ)$/u,
];
