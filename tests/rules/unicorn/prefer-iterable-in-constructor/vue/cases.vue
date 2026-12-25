<script lang="ts">
const shared = new Set();
for (const ñ of ['é😀']) shared.add(ñ);
export { shared };
</script>
<script setup lang="ts">
const props = defineProps<{ entries: [string, number][] }>();
const own = new Map<string, number>()
for (const [key, value] of props.entries) {
  own.set(key, value)
}
const search = new URLSearchParams(Object.entries({ ñ: '1' }));
</script>
<template>
  <p :title="new URLSearchParams(Object.entries({ a: '1' })).toString()">ñ {{ own.size }}</p>
</template>
