<script lang="ts">
export const known = { ...(Math.random() > 0.5 ? { a: 1 } : {}) };
export default { name: 'Cases' };
</script>
<script setup lang="ts">
const { flag, data } = defineProps<{ flag: boolean; data?: object }>();
const object = { ...(flag ? { a: 'ñ 😀' } : {}), ...(!!flag && data) };
function read() {
  return { ...(flag ? {} : data) };
}
</script>
<template>
  <p v-bind="{ ...(flag ? data : {}) }" @click="read()">{{ object }}{{ { ...(!!flag && data) } }}</p>
</template>
