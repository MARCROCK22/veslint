<script setup lang="ts">
const size = 2 ^ 8; /* ñ 😀 */ const other = 10 ^ 3;
</script>
<template><p :title="String(2 ^ 8)">{{ 2 ^ 8 }}{{ size }}{{ other }}</p></template>
