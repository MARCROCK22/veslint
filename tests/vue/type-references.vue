<template>
  <div v-for="item in items" :key="item.id">
    {{ (x as Outer.Inner) }} {{ (x as Intl.NumberFormat) }} {{ (x as item.Foo) }}
    {{ function <T>(a: T.Foo, b: T) { return a as T.Bar.Baz } }}
    {{ <T,>(a: T.Foo): a is T => a as typeof a.b }}
    {{ (x as A extends { a: (infer U)[], b: (c: infer V) => W } ? U | V : U) }}
    {{ (x as A extends (B extends infer U ? U : never) ? U : never) }}
    {{ (x as A extends { [K in keyof B]: infer U extends K } ? U : K) }}
    {{ (x as A extends (y: B extends infer P ? P : infer Q) => infer R ? P | Q | R : R) }}
    {{ class implements N.I<T.U> { a!: N.J } }}
    <button @click="enum E { a }; let y: E.a; type T = {}; let z: T.a; namespace M { export type X = 1 }; let w: M.X; interface I extends T.B {}" />
  </div>
</template>
<script setup lang="ts" generic="G extends { id: number }, H extends G['id']">
const x = 1
</script>
