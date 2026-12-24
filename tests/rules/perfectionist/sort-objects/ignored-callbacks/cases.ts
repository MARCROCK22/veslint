declare const other: any;
declare function computed<T>(f: () => T): T;
declare function run<T>(f: () => T): T;
export const { b = computed(() => a), a } = other;
export const { d = run(() => c), c } = other;
