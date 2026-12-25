interface Mutable {
  a: number;
}
export type Chosen<T, V> = T extends string ? V : never;
export type Written<T> = T extends string ? Mutable : never;
export declare function choose<T, V>(value: T, other: V): T extends string ? V : never;
