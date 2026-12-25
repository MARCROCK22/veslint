<script lang="ts">
const table = { a: 1, b: 2 };
const { a: first } = table;
const { b: second } = table;
export const all = [first, second];
export default { name: 'Cases' };
</script>
<script setup lang="ts">
const source = { a: 1, b: 'ñ 😀' };
const { a } = source;
const { b } = source;
const props = defineProps<{ c: number }>();
const { c } = props;
const used = String(1);
const { length } = used;
function read() {
  const inner = String(2);
  const { length } = inner;
  return length;
}
</script>
<template>
  <p @click="() => { const x = read(); const { toString } = x; toString(); }">{{ a }}{{ b }}{{ c }}{{ length }}{{ used }}</p>
</template>
