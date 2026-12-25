<script setup lang="ts">
const { size, big } = defineProps<{ size: number; big: bigint }>();
/* ñ 😀 */ const less = size * -1;
const none = big * -1;
</script>
<template><p :title="String(size * -1)">{{ -1 * size }}{{ less }}{{ none }}</p></template>
