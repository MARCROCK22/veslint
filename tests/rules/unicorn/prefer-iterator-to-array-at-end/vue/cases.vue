<script lang="ts">
const map = new Map([['é😀', 1]]);
export const shared = map.keys().toArray().map((x) => x + 'é😀');
</script>
<script setup lang="ts">
const props = defineProps<{ iterator: IteratorObject<number> }>();
const own = props.iterator
  .toArray()
  .filter((x) => x > 1);
</script>
<template>
  <p :title="map.keys().toArray().map((x) => x).join()">ñ {{ iterator.toArray().map((x) => x) }}</p>
</template>
