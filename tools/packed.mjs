// The writer of the streams of numbers of the generated tables, which packed/packed.v reads: five
// bits per character of a 64-character alphabet, the lowest first, with the sixth bit set on every
// character but the last of a number.
const alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';

export class Stream {
  constructor() {
    this.chars = [];
  }
  num(n) {
    if (!Number.isSafeInteger(n) || n < 0) throw new Error(`cannot encode ${n}`);
    do {
      const digit = n % 32;
      n = Math.floor(n / 32);
      this.chars.push(alphabet[digit + (n > 0 ? 32 : 0)]);
    } while (n > 0);
  }
  signed(n) {
    this.num(n >= 0 ? n * 2 : -n * 2 - 1);
  }
  toString() {
    const lines = [];
    for (let i = 0; i < this.chars.length; i += 100) lines.push(this.chars.slice(i, i + 100).join(''));
    return lines.join('\n');
  }
}

// writeRanges writes sorted ranges [first, last, value]: those next to each other with the same value
// as one; `values` tells whether the values are written.
export function writeRanges(list, values = false) {
  const merged = [];
  for (const [first, last, value] of list) {
    const previous = merged.at(-1);
    if (previous && previous[1] + 1 === first && previous[2] === value) previous[1] = last;
    else merged.push([first, last, value]);
  }
  const out = new Stream();
  out.num(merged.length);
  let at = 0;
  for (const [first, last, value] of merged) {
    if (first < at || last < first) throw new Error('ranges that are not sorted');
    out.num(first - at);
    out.num(last - first);
    if (values) out.num(value);
    at = last + 1;
  }
  return out;
}
