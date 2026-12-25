// The code of the tests of the rule that run it (`nodeTest`), which are not in upstream.json.
{
  const array = [1];
  const calls = [];
  for (let index = 0; index < array.length; index++) {
    calls.push(0) // keep
    const element = array[index];
    [1].forEach(value => calls.push(value));
    calls.push(element);
  }
  JSON.stringify(calls);
}
{
  const array: any[] = [function (this: any) {return this === array}]; const calls = []; for (let index = 0; index < array.length; index++) {calls.push(array[index]())} JSON.stringify(calls)
}
{
  const array: any[] = [function (this: any) {return this === array}]; const calls = []; for (let index = 0; index < array.length; index++) {calls.push(array[index]`template`)} JSON.stringify(calls)
}
{
  const array: any[] = [function (this: any) {return this === array}]; const calls = []; for (let index = 0; index < array.length; index++) {calls.push((array?.[index])())} JSON.stringify(calls)
}
{
  const array: any[] = [function (this: any) {return this === array}]; const calls = []; for (let index = 0; index < array.length; index++) {calls.push((array?.[index])`template`)} JSON.stringify(calls)
}
export {};
