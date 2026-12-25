// The `export` of a function is part of its TypeScript node.
enum Fruit {
  Apple,
  Banana,
}
export function declared(): Fruit {
  return 1;
}
export async function later(): Promise<Fruit> {
  return 1;
}
export default function (): Fruit {
  return 1;
}
export function inferred(fruit: Fruit) {
  return fruit;
}
export const arrow = (): Fruit => 1;
export const expression = function (): Fruit {
  return 1;
};
export class Basket {
  fruit(): Fruit {
    return 1;
  }
}
export function outer() {
  return function (): Fruit {
    return 1;
  };
}
inferred(1);
declared.call(undefined);
