declare const array: number[] | undefined;
for (const x of array ?? []) console.log(x);
if (array) {
  for (const x of array) console.log(x);
}
