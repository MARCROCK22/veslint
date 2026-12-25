// The only use of the type parameter has type arguments of its own: the fix replaces them too.
declare function plain<Readonly>(value: Readonly<string[]>): void;
declare function union<Box extends string | number>(value: Box<string>[]): void;
declare function inFunction<T extends () => void>(value: T<number> | string): void;
export { plain, union, inFunction };
