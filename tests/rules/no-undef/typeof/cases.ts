// Reported: also the operand of typeof.
typeof missing;
if (typeof missing === 'undefined') {
}
typeof (missing);
typeof typeof missing;
typeof missing.a;
type Query = typeof missing;
// Not reported.
typeof Object;
let known = 1;
typeof known;
export { Query };
