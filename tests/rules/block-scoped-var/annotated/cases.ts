// The names of the problem end after their type annotation.
export function f(condition: boolean) {
  if (condition) {
    var a: any = 1;
    var b: string | undefined;
  } else {
    var a: any = 2;
    var b: string | undefined;
  }
  {
    var a: any;
  }
  return [a, b];
}
