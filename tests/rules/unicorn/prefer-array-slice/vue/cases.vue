<script lang="ts">
const shared = [1, 2];
export const inModule = shared.splice(-1)[0];
</script>
<script setup lang="ts">
const { items } = defineProps<{ items: number[] }>();
const last = items.splice(-1).at(0);
</script>
<template>
  <p :title="String(shared.splice(-1)[0])" @click="items.splice(1)[0]">ñ 😀 {{ last }}{{ items.splice(-1).at(0) }}</p>
</template>
