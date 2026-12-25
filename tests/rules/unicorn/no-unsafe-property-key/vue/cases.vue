<script lang="ts">
const table: Record<string, number> = {};
// @ts-ignore
export const known = table[{}];
</script>
<script setup lang="ts">
const { list, name } = defineProps<{ list: string[]; name: string }>();
// @ts-ignore
const wrong = table[list];
const right = table[name];
// @ts-ignore
const more = { [list]: 'ñ 😀', [name]: 1, [table]: 1 };
</script>
<template>
  <p :title="table[list]">{{ table[{}] }}{{ wrong }}{{ right }}{{ more }}</p>
</template>
