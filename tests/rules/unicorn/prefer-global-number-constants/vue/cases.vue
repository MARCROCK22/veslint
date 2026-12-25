<script lang="ts">
export const limit = Number.POSITIVE_INFINITY;
</script>
<script setup lang="ts">
/* ñ 😀 */ const none = Number.NaN;
const less = Number.NEGATIVE_INFINITY;
</script>
<template><p :title="String(Number.NaN)">{{ Number.NaN }}{{ none }}{{ less }}</p></template>
