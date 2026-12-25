<script lang="ts">
const map = new Map([['é😀', 1]]);
map.keys().map((x) => x + 'é😀');
export { map };
</script>
<script setup lang="ts">
const props = defineProps<{ iterator: IteratorObject<number>; items: number[] }>();
props.iterator.map((x) => x);
props.items.map((x) => x);
</script>
<template>
  <p @click="iterator.map((x) => x)">ñ {{ iterator.map((x) => x) }}</p>
  <p @click="iterator.map((x) => x); items.values().take(1);">ñ</p>
</template>
