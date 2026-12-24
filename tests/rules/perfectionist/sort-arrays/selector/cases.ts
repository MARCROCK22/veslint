const x = 1;
export const sortedNames = ['c', x, 'a', ...[1, 2], 'b', 'B', , 'A'];
export const others = ['c', 'a', 'b'];
export const numbers = [1, 10, 2];
export const viaNew = new Array(3, 1, 2);
export const viaCall = Array(3, 1, 2);
export const setOfNumbers = new Set([3, 1, 2]);
export const nested = [[2, 1], ['b', 'a']];
export const included = [2, 3].includes(2);
export const sortedComments = [
  'b', // b
  // a
  'a',
  'zz',
  // eslint-disable-next-line perfectionist/sort-arrays
  'z',
  'c',
];
