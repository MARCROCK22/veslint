// The code of the tests of the rule that run it (`nodeTest`), which are not in upstream.json.
declare const items: AsyncIterable<number>;
declare function transform(value: number): Promise<number>;
{
  (async () => { const result = []; for await (const item of items) result.push(await transform(item)); return result; })();
}
export {};
