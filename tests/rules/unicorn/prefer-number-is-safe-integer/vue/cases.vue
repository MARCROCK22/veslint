<script setup lang="ts">
const { size } = defineProps<{ size: number }>();
/* ñ 😀 */ const whole = Number.isInteger(size);
const other = size % 1 === 0;
</script>
<template><p :title="String(size % 1 === 0)">{{ Number.isInteger(size) }}{{ whole }}{{ other }}</p></template>
