// The code of the tests of the rule that run it (`nodeTest`), which are not in upstream.json.
declare function read(value: number): number;
{
  const seen: unknown[] = [];
  for (const [, value] of [read(/* keep */ 1), read(2)].entries()) { seen.push(value); }
  for (const [index] of [read(1), read(2)].entries(/* keep */)) { seen.push(index); }
  for (const [, {/* keep */ value}] of [{value: read(1)}, {value: read(2)}].entries()) { seen.push(value); }
}
export {};
