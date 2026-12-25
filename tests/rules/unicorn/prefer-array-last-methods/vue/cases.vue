<script lang="ts">
const shared = [1, 2];
export const inModule = shared.toReversed().find(value => value > 1);
</script>
<script setup lang="ts">
const { items } = defineProps<{ items: number[] }>();
const found = items.toReversed().indexOf(1);
</script>
<template>
  <p :title="String(shared.toReversed().find(value => value > 1))">ñ 😀 {{ found }}{{ items.toReversed().reduce((sum, value) => sum + value) }}</p>
</template>
