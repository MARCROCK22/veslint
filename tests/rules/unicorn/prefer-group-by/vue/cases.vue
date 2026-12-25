<script lang="ts">
export function shared(items: { type: string }[]) {
  return items.reduce((groups, item) => {
    (groups[item.type] ??= []).push(item);
    return groups;
  }, {});
}
</script>
<script setup lang="ts">
const { items } = defineProps<{ items: { type: string }[] }>();
const groups = {};
for (const item of items) {
  (groups[item.type] ??= []).push(item);
}
</script>
<template>
  <p :title="String(items.reduce((all, item) => { (all[item.type] ??= []).push(item); return all; }, {}))">ñ 😀 {{ groups }}{{ shared(items) }}</p>
</template>
