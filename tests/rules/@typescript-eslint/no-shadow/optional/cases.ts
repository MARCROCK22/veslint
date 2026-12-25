// The place of an optional parameter without a type has its `?`.
export const value = 1;
export const read = (value?, other?) => [value, other];
export function write(value?, other?: number) {
  return (other? ) => [value, other];
}
