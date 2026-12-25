<script lang="ts">
export const listen = (element: HTMLElement) => window.addEventListener('resize', () => element.offsetWidth);
</script>
<script setup lang="ts">
declare const element: HTMLElement, size: { offsetWidth: number };
window.addEventListener('resize', () => element.offsetWidth);
window.addEventListener('scroll', () => element.getBoundingClientRect());
window.addEventListener('resize', () => size.offsetWidth);
const handler = () => innerWidth;
window.addEventListener('resize', handler);
</script>
<template>
  <button @click="window.addEventListener('resize', () => element.offsetWidth)">a</button>
</template>
