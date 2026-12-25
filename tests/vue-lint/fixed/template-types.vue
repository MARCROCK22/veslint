<script setup lang="ts">
const value: unknown = 1;
</script>

<template>
  <p :title="(value as { a: string } | string) as string">
    {{ value as {a: string, b?: number} }}
  </p>

  <p :title="(value as [string, number])[0]">
    {{ (value as [ string, number ])[1] }}
  </p>

  <p :title="(value as { a: string; b: number }).a">
    {{ (value as { [key: string]: number }).a }}
  </p>

  <p :title="(value as (a: string, b: number)=>string)('a', 1)">
    {{ (value as new () => { c: number }).name }}
  </p>

  <p :title="(value as Record<'a', string>).a">
    {{ (value as { readonly [K in 'a' | 'b']: string }).a }}
  </p>

  <p :title="(value as Array<{ 'a-b': string, 'c': number }>)[0]!['a-b']">
    {{ (value as string|number) }}
  </p>

  <p :title="(value as string&{ a: 1 }).a">
    {{ value as typeof value extends string ? {x:1} : { y: 2 } }}
  </p>

  <p
    :title="(value as {
      a: string,
      'b': number }
    ).a"
    @click="(event: { a: string }) => {
      const copy: {a:string} = event; return copy.a
    }"
  >
    {{ value satisfies unknown }}
  </p>

  <p
    v-for="(item, index) in (value as { id: string }[])"
    :key="item.id"
  >
    {{ index }}
  </p>
</template>
