<script lang="ts">
declare const other: string;
export const known = 'ñ 😀'.replace('a', other);
</script>
<script setup lang="ts">
const { text, value, list } = defineProps<{ text: string; value: string; list: DOMTokenList }>();
const clean = text.replaceAll('a', value) + text.replace('a', () => value);
list.replace('a', value);
</script>
<template>
  <p :title="text.replace('a', value)">{{ clean }}{{ text.replace('a', value) }}</p>
</template>
