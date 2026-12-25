<script setup lang="ts">
const { test, box } = defineProps<{ test: boolean; box: { x: number; y: number } }>();
function call(value: string | number, other?: number) {
  return `${value}${other}`;
}
const calls = test ? call('ñ') : call('😀');
</script>
<template>
  <p :title="test ? call(1) : call(2)" :class="{ a: test ? call(1) : call(2) }">ñ 😀 {{ test ? call('ñ') : call('😀') }}{{ calls }}</p>
  <p :[test?call(1):call(2)]="1">{{ (test ? call(1) : call(2)) }}</p>
  <p>{{ test ? { a: 1, b: 1 } : { a: 1, b: 2 } }}{{ test ? { a: call(1), b: 1 } : { a: call(1), b: 2 } }}</p>
  <p>{{ test ? 'x' in box : 'y' in box }}{{ test ? [1, 2] : [1, 3] }}{{ test ? new Date(1) : new Date(2) }}</p>
  <p>{{ test ? call(/* keep */ 1) : call(2) }}{{ test ? call("a&amp;b", 1) : call("a&amp;b", 2) }}</p>
  <p>{{ [1].map(() => { return test ? call(1) : call(2); }) }}{{ [1].map(() => test ? call(1) : call(2)) }}</p>
  <button @click="test ? call(1) : call(2)">{{ test ? box.x + 1 : box.x + 2 }}</button>
  <button @click="() => { test ? call(1) : call(2); }"></button>
  <i v-for="item of (test ? [1, 2] : [1, 3])" :key="item">{{ test ? call(item, 1) : call(item, 2) }}</i>
  <i v-if="test ? call(1) : call(2)"></i>
</template>
