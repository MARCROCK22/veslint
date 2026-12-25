<script setup lang="ts">
const { a, b, kind } = defineProps<{ a: boolean; b: boolean; kind: 'a' | 'b' | 'c' }>();
const both = a ? (b ? 'ñ' : '😀') : '😀';
const chain = kind === 'a' ? 1 : kind === 'b' ? 2 : 1;
</script>
<template>
  <p :title="a ? (b ? 'x' : 'y') : 'y'">{{ a ? (b ? 'x' : 'y') : 'y' }}{{ both }}{{ chain }}</p>
</template>
