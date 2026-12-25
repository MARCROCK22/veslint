<script lang="ts">
export const { size } = { size: 1, ...globalThis };
export default { name: 'Cases' };
</script>
<script setup lang="ts">
const props = defineProps<{ a?: number; b?: string }>();
const { a, b: text } = { a: 1, b: 'ñ 😀', ...props };
function read(options: { c?: number }) {
  const { c } = { c: 1, ...options };
  return c;
}
</script>
<template>
  <p @click="() => { const { d } = { d: 1, ...props }; read({ c: d }); }">{{ a }}{{ text }}</p>
</template>
