<script setup lang="ts">
const { text } = defineProps<{ text: string }>();
/* ñ 😀 */ const size = parseInt(text, 10);
const other = Number.parseFloat(text);
</script>
<template><p :title="String(parseInt(text, 10))">{{ parseFloat(text) }}{{ size }}{{ other }}</p></template>
