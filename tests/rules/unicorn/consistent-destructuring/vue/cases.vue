<script lang="ts">
export const table = { a: 1, b: 2 };
const { a: first } = table;
export const again = [first, table.a];
export default { name: 'Cases' };
</script>
<script setup lang="ts">
const props = defineProps<{ a: number; b: string }>();
const source = { a: 1, b: 'ñ 😀' };
const { a, b } = source;
const sum = source.a + 1;
function read() {
  return [source.a, source.b];
}
console.log(props.a, table.b, source.b);
</script>
<template>
  <p :title="source.b" @click="read()">{{ source.a }}{{ a }}{{ b }}{{ sum }}</p>
</template>
