<script lang="ts">
declare const other: string;
export const known = /^ñ/.test(other);
</script>
<script setup lang="ts">
const { text, any } = defineProps<{ text: string; any: any }>();
const found = /^ñ 😀/.test(text) || text.indexOf('a') === 0;
const maybe = /^a/.test(any);
const end = 'a' !== text.slice(-1);
</script>
<template>
  <p v-if="/^a/.test(text)" :title="String(text.indexOf('a') === 0)">{{ found }}{{ maybe }}{{ end }}{{ text.slice(0, 1) === 'a' }}</p>
</template>
