// The code of the tests of the rule that run it (`nodeTest`), which are not in upstream.json.
declare const _: { last<T>(array: T[]): T };
declare function getItems(): number[];
{
  function read() {return(_).last(getItems(/* keep */));} read();
}
{
  const array = [class { value = 1; }]; new array[array.length - 1]().value;
}
{
  const array = [{Constructor: class { value = 1; }}]; new array[array.length - 1].Constructor().value;
}
{
  const array = [{tag(..._: unknown[]) { return class { value = 1; }; }}]; new array[array.length - 1].tag`template`().value;
}
{
  const array: any[] = [function (this: any) { return this === array; }]; array[array.length - 1]();
}
{
  const array = [function (this: any) { return this.length; }]; array.slice(-1)[0]();
}
export {};
