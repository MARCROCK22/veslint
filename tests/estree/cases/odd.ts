// What nobody writes and TypeScript's parser takes: a `for` that declares nothing, the keyword `import`
// as an operand and a class expression with the modifier `export`.
for (let ; true; ) {}
for (var /* a */ ; ; ) {}
import < 'x';
typeof @a export default class Name {}
new @a
export default class {};
b = @a export class C {};
