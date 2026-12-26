/* eslint unicorn/consistent-boolean-name: [2, {ignore: [null, 1.5, [undefined, "zip"], true]}], unicorn/catch-error-name: [2, {ignore: [/^ugh$/i, {}]}] */
/* eslint import-x/consistent-type-specifier-style: [2, undefined] */
// A rule makes a pattern of whatever its option has: /null/u, /1.5/u, /,zip/u, /true/u and /[object Object]/u.
import { type Shape } from './undefined-options';

export const nullable: boolean = true;
export const zipped: boolean = true;
export const trued: boolean = false;

export function read(shape: Shape): number {
  try {
    return shape.side;
  } catch (Ugh) {
    console.log(Ugh);
  }
  try {
    return shape.side;
  } catch (job) {
    console.log(job);
  }
  try {
    return shape.side;
  } catch (fizz) {
    console.log(fizz);
  }
  return 0;
}
