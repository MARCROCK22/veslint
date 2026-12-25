<script lang="ts">
export const first = new URL('../assets/logo.svg', import.meta.url);
export const second = new URL('../assets/LOGO.svg', import.meta.url);
</script>
<script setup lang="ts">
const third = new URL('./missing.svg', import.meta.url);
const fourth = new URL("../Guide.md?a", import.meta.url);
</script>
<template>
  <img src="./missing.svg" :alt="new URL('./missing.svg', third).href">
  <a href="./missing.html">{{ fourth }}</a>
</template>
<style>
p { background: url("./missing.svg"); }
</style>
