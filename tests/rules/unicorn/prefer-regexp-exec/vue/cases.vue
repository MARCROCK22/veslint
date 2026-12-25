<script lang="ts">
declare const other: string;
export const known = other.match(/a/);
</script>
<script setup lang="ts">
const { text } = defineProps<{ text: string }>();
const found = text.match(/ñ 😀/);
const all = text.match(/a/g);
</script>
<template>
  <p :title="text.match(/a/)?.[0]">{{ found }}{{ all }}{{ 'a'.match(/a/) }}</p>
</template>
