// With a rule veslint does not have (no-debugger and no-extra-semi are on here). A directive that
// names it is not judged by veslint, so here each one suppresses a real problem.
declare const p: Promise<number>;
async function f() {
  // eslint-disable-next-line no-debugger
  debugger;
  // eslint-disable-next-line no-extra-semi, @typescript-eslint/no-floating-promises
  p;;
  // eslint-disable-next-line @typescript-eslint/await-thenable, no-multi-spaces
  p;
  // eslint-disable-next-line not-a/plugin-rule
  p;
  // eslint-disable-next-line @typescript-eslint/no-floating-promises
  p;
}
export { f };
