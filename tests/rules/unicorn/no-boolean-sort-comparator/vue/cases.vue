<script lang="ts">
const numbers = [3, 1, 2];
numbers.sort((a, b) => a > b);
const before = (a: number, b: number): boolean => a < b;
</script>
<script setup lang="ts">
const sorted = numbers.toSorted((ñ, é) => ñ < é);
numbers.sort(before);
new Set([1]).sort((a, b) => a > b);
</script>
<template>
  <p :title="numbers.toSorted((a, b) => a > b)">ñ {{ numbers.toSorted((a, b) => a > b) }}</p>
  <button @click="numbers.sort((a, b) => a < b); numbers.sort(before);">😀</button>
</template>
