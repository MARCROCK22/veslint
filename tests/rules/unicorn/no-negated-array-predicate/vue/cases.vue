<script lang="ts">
const shared = [1];
export const inModule = !shared.some(value => value > 1);
</script>
<script setup lang="ts">
const { items, set } = defineProps<{ items: { a: number; b: string[] }[]; set: Set<number> }>();
const array = [1, 2, 3];
const missing = !array.some(value => value === 1);
function test(...values: unknown[]) {
  return !items.every(item => !values.includes(item));
}
function setup() {
  return!array.some(value => value > 1)
}
</script>
<template>
  <p v-if="!array.some(value => test(value))">ñ {{ !array.every(value => test(value)) }}</p>
  <p v-else-if="![].some(value => test(value))">{{ !array.some(value => !test(value)) }}{{ !array.some(value => !({})) }}</p>
  <p v-else-if="!(array.some(value => test(value)))">{{ !array.some(value => (test(value))) }}</p>
  <p v-else v-show="!array.some(value => value === 1 && test(value))"></p>
  <p :title="!array.some(value => value) ? 'a' : '😀'" :class="{ a: !array.some(value => value), b: !array.every(value => !value) }"></p>
  <p :a='!items.some(item => item["a"])' :b=!array.some(Boolean) :c="!items.some(item => item.a &gt; 1 &amp;&amp; item.b)"></p>
  <p :a="!items.some(item => item.a &gt; 1)" :b="!items.some(item => !(item.a &gt; 1))">{{ !items.some(item => item.a &gt; 1) }}</p>
  <p v-for="item in !array.some(value => value) ? items : []" :key="item.a">{{ !item.b.some(value => value) }}</p>
  <p v-for="item of!array.some(value => value) ? items : []" :key="item.a" :[`a${!array.some(value=>value)}`]="1"></p>
  <button @click="!array.some(value => value)" @focus="() => !array.every(value => value)"></button>
  <button @click="test(!array.some(value => value))" @focus="$emit('é', !array.every(value => value))"></button>
  <button @click="setup()
![1].every(value => value > 0)"></button>
  <button @click="setup()
!([1].every(value => value > 0))"></button>
  <button @click="setup()
!{ array: [1] }.array.some(value => value)"></button>
  <button @click="return!array.some(value => value)"></button>
  <button @click="if (!array.some(value => value)) setup()"></button>
  <button @click="() => { return !
array.every(value => value); }"></button>
  <button @click="() => { return !
array.every(value => value) && test(); }"></button>
  <button @click="() => { throw !
array.every(value => value) && test(); }"></button>
  <button @click="function () { return !array.every(value => value); }"></button>
  <div>{{ (() => { setup()
![1].every(value => value > 0) })() }}</div>
  <div>{{ (() => !array.every(value => value))() }}</div>
  <div>{{ () => !{ array: [1] }.array.some(value => value) }}{{ !{ array: [1] }.array.some(value => value) }}</div>
  <div>{{ ! /* keep */ array.some(value => test(value)) }}</div>
  <div :class="!array.some(value => !/* keep */value)"></div>
  <div>{{ !array.every(value => test(/* keep */ value)) }}</div>
  <div>{{ !array.every(value => (/* keep */ value)) }}</div>
  <div>{{ !array.some(value => (((value /* keep */)))) }}</div>
  <div>{{ !array.every(value => /* before */ (value) /* after */) }}</div>
  <div>{{ !array.some(value => { /* keep */ return test(value); }) }}</div>
  <div>{{ !array.some(value => { return test(/* keep */ value); }) }}</div>
  <div>{{ !array.some(value => { return test(value); }) }}</div>
  <div>{{ !array.some(function (value) { return !test(value); }, 1) }}</div>
  <div>{{ typeof!array.some(value => value) }}{{ 1 in!array.some(value => value) }}{{ !array.some(value => value)in items }}</div>
  <div>{{ !set.some(value => value) }}{{ !shared.some(value => value) }}{{ !unknown.some(value => value) }}</div>
  <div>{{ !(new Set([1])).some(value => value) }}{{ !'text'.some(value => value) }}{{ !(items as unknown[]).some(value => value) }}</div>
  <div>{{ ((list: Set<number>) => !list.some(value => value))(set) }}{{ !array.some(value => value)! }}</div>
  <div>{{ !array.some(value => value as unknown) }}{{ !array.some((value): boolean => !!value) }}{{ !array?.some(value => value) }}</div>
  <slot v-slot="{ a = !array.some(value => value) }">{{ !a.some(value => value) }}</slot>
</template>
