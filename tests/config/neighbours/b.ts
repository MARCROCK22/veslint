// A configuration comment turns off the rules veslint does not have that the configuration turns
// on: no rule is left that veslint cannot judge a directive by, in this file.
/* eslint no-debugger: "off", no-extra-semi: 0 */
/* eslint not-a/plugin-rule: "error" */
declare const p: Promise<number>;
async function f() {
  // eslint-disable-next-line no-debugger
  p;
  // eslint-disable-next-line no-extra-semi, @typescript-eslint/no-floating-promises
  p;
  // eslint-disable-next-line
  void 0;
  // eslint-disable-next-line
  p;
  /* eslint-disable no-extra-semi, no-debugger */
  void 1;;
  /* eslint-enable no-extra-semi */
}
export { f };
