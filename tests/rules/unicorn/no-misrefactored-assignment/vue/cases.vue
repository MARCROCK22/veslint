<script setup lang="ts">
let count = 0;
const step = 1; /* ñ 😀 */ count += count + step;
</script>
<template><p @click="count += count + step">{{ count }}{{ step }}</p></template>
