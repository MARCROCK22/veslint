// The code of the tests of the rule that run it (`nodeTest`), which are not in upstream.json.
{
  const array = [1, 2, 3];
  const seen: number[] = [];
  const result = (/* keep */ array).reverse().find(/* predicate */ value => {
    seen.push(value);
    return value === 2;
  });
  JSON.stringify({array, seen, result});
}
{
  const array = [1, 2, 3];
  const seen: number[] = [];
  const result = (/* keep */ array).toReversed().find(/* predicate */ value => {
    seen.push(value);
    return value === 2;
  });
  JSON.stringify({array, seen, result});
}
export {};
