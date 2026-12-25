// A configuration comment turns on a rule veslint does not have: a directive that names it
// suppresses its problem.
/* eslint no-multi-spaces: "error" */
declare const p: Promise<number>;
async function f() {
  // eslint-disable-next-line no-multi-spaces
  void  1;
  // eslint-disable-next-line no-multi-spaces, @typescript-eslint/no-floating-promises
  void  2, p;
  // eslint-disable-next-line no-multi-spaces, @typescript-eslint/no-floating-promises
  void  3;
}
export { f };
