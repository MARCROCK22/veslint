<script setup lang="ts">
const { list, set } = defineProps<{ list: number[]; set: Set<number> }>();
const own = [1]; /* ñ 😀 */ own.map(String);
list.map(String);
new Set([1]).has(1);
</script>
<template><p @click="own.map(String)">{{ list }}{{ set }}</p></template>
