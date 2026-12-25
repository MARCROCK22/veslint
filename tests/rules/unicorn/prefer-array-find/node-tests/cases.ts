// The code of the tests of the rule that run it (`nodeTest`), which are not in upstream.json.
{
  const array = [function (this: any) { return this.length; }];
  array.filter(value => true)[0]();
}
{
  const array = [function (this: any) { return this.length; }];
  array.filter(value => true).slice(-1)[0]();
}
{
  const array = [function (this: any) { return this.length; }];
  const items = array.filter(value => true); items[0]();
}
{
  [{id: 2}, {id: 0}, {id: 3}].filter(value => value.id > 1)[0];
  [{id: 2}, {id: 0}, {id: 3}].filter(value => value.id > 1).shift();
  [{id: 2}, {id: 0}, {id: 3}].filter(value => value.id > 1).at(0);
  const [item] = [{id: 2}, {id: 0}, {id: 3}].filter(value => value.id > 1); item;
  const items = [{id: 2}, {id: 0}, {id: 3}].filter(value => value.id > 1); items[0];
  [{id: 2}, {id: 0}, {id: 3}].filter(value => value.id > 1).pop();
  [{id: 2}, {id: 0}, {id: 3}].filter(value => value.id > 1).at(-1);
  [{id: 2}, {id: 0}, {id: 3}].filter(value => value.id > 1).slice(-1)[0];
  [{id: 2}, {id: 0}, {id: 3}].filter(value => value.id > 1).slice(-1).pop();
}
{
  let item; [item] = [{id: 2}, {id: 0}, {id: 3}].filter(value => value.id > 1); item;
}
{
  [{id: 2}, {id: 0}, {id: 3}].filter(function (value) { return value.id > 1; })[0];
  [{id: 2}, {id: 0}, {id: 3}].filter(function (value) { return value.id > 1; }).shift();
  [{id: 2}, {id: 0}, {id: 3}].filter(function (value) { return value.id > 1; }).at(0);
  const [item] = [{id: 2}, {id: 0}, {id: 3}].filter(function (value) { return value.id > 1; }); item;
  const items = [{id: 2}, {id: 0}, {id: 3}].filter(function (value) { return value.id > 1; }); items[0];
  [{id: 2}, {id: 0}, {id: 3}].filter(function (value) { return value.id > 1; }).pop();
  [{id: 2}, {id: 0}, {id: 3}].filter(function (value) { return value.id > 1; }).at(-1);
  [{id: 2}, {id: 0}, {id: 3}].filter(function (value) { return value.id > 1; }).slice(-1)[0];
  [{id: 2}, {id: 0}, {id: 3}].filter(function (value) { return value.id > 1; }).slice(-1).pop();
}
{
  let item; [item] = [{id: 2}, {id: 0}, {id: 3}].filter(function (value) { return value.id > 1; }); item;
}
{
  [{id: 2}, {id: 0}, {id: 3}].filter(({id}) => id > 1)[0];
  [{id: 2}, {id: 0}, {id: 3}].filter(({id}) => id > 1).shift();
  [{id: 2}, {id: 0}, {id: 3}].filter(({id}) => id > 1).at(0);
  const [item] = [{id: 2}, {id: 0}, {id: 3}].filter(({id}) => id > 1); item;
  const items = [{id: 2}, {id: 0}, {id: 3}].filter(({id}) => id > 1); items[0];
  [{id: 2}, {id: 0}, {id: 3}].filter(({id}) => id > 1).pop();
  [{id: 2}, {id: 0}, {id: 3}].filter(({id}) => id > 1).at(-1);
  [{id: 2}, {id: 0}, {id: 3}].filter(({id}) => id > 1).slice(-1)[0];
  [{id: 2}, {id: 0}, {id: 3}].filter(({id}) => id > 1).slice(-1).pop();
}
{
  let item; [item] = [{id: 2}, {id: 0}, {id: 3}].filter(({id}) => id > 1); item;
}
{
  [{id: 2}, {id: 0}, {id: 3}].filter((value, index) => index > 0 && value.id > 1)[0];
  [{id: 2}, {id: 0}, {id: 3}].filter((value, index) => index > 0 && value.id > 1).shift();
  [{id: 2}, {id: 0}, {id: 3}].filter((value, index) => index > 0 && value.id > 1).at(0);
  const [item] = [{id: 2}, {id: 0}, {id: 3}].filter((value, index) => index > 0 && value.id > 1); item;
  const items = [{id: 2}, {id: 0}, {id: 3}].filter((value, index) => index > 0 && value.id > 1); items[0];
  [{id: 2}, {id: 0}, {id: 3}].filter((value, index) => index > 0 && value.id > 1).pop();
  [{id: 2}, {id: 0}, {id: 3}].filter((value, index) => index > 0 && value.id > 1).at(-1);
  [{id: 2}, {id: 0}, {id: 3}].filter((value, index) => index > 0 && value.id > 1).slice(-1)[0];
  [{id: 2}, {id: 0}, {id: 3}].filter((value, index) => index > 0 && value.id > 1).slice(-1).pop();
}
{
  let item; [item] = [{id: 2}, {id: 0}, {id: 3}].filter((value, index) => index > 0 && value.id > 1); item;
}
{
  const calls: number[] = []; const item = [1, 2].filter(value => calls.push(value))[0]; JSON.stringify({item, calls});
}
{
  let count = 0; const item = [1, 2].filter(value => (count++, value > 0)).at(-1); JSON.stringify({item, count});
}
{
  const calls: number[] = []; const isPositive = (value: number) => calls.push(value); const item = [1, 2].filter(isPositive).shift(); JSON.stringify({item, calls});
}
{
  const calls: number[] = []; const item = [1, 2].filter(value => calls.push(value)).pop(); JSON.stringify({item, calls});
}
export {};
