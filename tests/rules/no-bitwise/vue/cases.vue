<script lang="ts">
export const a = 1 | 2;
</script>
<script setup lang="ts">
const b = ~a;
</script>
<template><p :title="a | 1" @click="b & 2">{{ a ^ 1 }}</p></template>
