declare function computed<T>(f: () => T): T;
declare function run<T>(f: () => T): T;
const b1 = computed(() => a1), a1 = 1;
const d1 = run(() => c1), c1 = 1;
