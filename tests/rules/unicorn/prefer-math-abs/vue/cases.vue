<script setup lang="ts">
const { size, limit, big } = defineProps<{ size: number; limit: number; big: bigint }>();
/* ñ 😀 */ const abs = size < 0 ? -size : size;
const out = size > limit || size < -limit;
const none = big < 0 ? -big : big;
</script>
<template><p :title="String(size < 0 ? -size : size)">{{ size > limit || size < -limit }}{{ abs }}{{ out }}{{ none }}</p></template>
