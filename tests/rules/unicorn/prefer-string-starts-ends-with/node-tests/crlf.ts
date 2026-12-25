const text: string = "abc";
export function run0() {
  return/^a/.test(text!);
}
export function run1() {
  return(0) === (text as string).indexOf("a");
}
export function run2() {
  return("a") === (text satisfies string).slice(0, 1);
}
export function run3() {
  return("c") === (<string>text).slice(-1);
}
