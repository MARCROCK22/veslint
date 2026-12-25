// No suggestion: the constant is used before the declaration of the function would be the same.
const parse = value => value;
export default parse;
export const other = parse(1);
