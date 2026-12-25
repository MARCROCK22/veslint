// unicorn/no-anonymous-default-export (81.0.2): the name goes before the type parameters.
export default async function* <T extends () => number>(value: T) { yield value(); }
