<script lang="ts">
export const known = 'ñ'.replaceAll('a', 'x').replaceAll('b', 'x');
</script>
<script setup lang="ts">
const { text } = defineProps<{ text: string }>();
const clean = text.replaceAll('a', '😀').replace(/b/g, '😀');
</script>
<template>
  <p :title="text.replaceAll('a', 'x').replaceAll('b', 'x')">{{ clean }}{{ text.replaceAll('a', 'x').replaceAll('b', 'x') }}</p>
</template>
