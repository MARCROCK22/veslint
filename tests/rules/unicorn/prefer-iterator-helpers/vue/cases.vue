<script lang="ts">
const map = new Map([['é😀', 1]]);
export const shared = [...map.keys()].find((x) => x === 'é😀');
</script>
<script setup lang="ts">
const props = defineProps<{ iterator: IteratorObject<number>; items: number[] }>();
const own = [...props.iterator].some((x) => x > 1);
const list = [...props.items].some((x) => x > 1);
const part = props.iterator.toArray().slice(1, 3);
</script>
<template>
  <p :title="[...map.keys()].find((x) => x)">ñ {{ iterator.toArray().slice(1) }}</p>
</template>
