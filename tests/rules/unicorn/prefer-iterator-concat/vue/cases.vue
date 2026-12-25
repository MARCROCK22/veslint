<script lang="ts">
export const shared = new Set([...['é😀'], ...['ñ']]);
</script>
<script setup lang="ts">
const props = defineProps<{ first: number[]; second: Iterable<number>; text: string }>();
const own = new Set([...props.first, ...props.second]);
const letters = new Set([...props.first, ...props.text]);
</script>
<template>
  <p :title="new Set([...first, ...first]).size">ñ {{ Array.from([...first, ...second]) }}</p>
  <p v-for="x in Array.from([...first, ...second])" :key="x">{{ x }}</p>
</template>
