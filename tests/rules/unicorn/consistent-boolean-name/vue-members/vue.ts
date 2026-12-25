export interface Ref<T> { value: T }
export declare function ref<T>(value: T): Ref<T>;
export declare function shallowRef<T>(value: T): Ref<T>;
export declare function computed<T>(getter: () => T): Readonly<Ref<T>>;
