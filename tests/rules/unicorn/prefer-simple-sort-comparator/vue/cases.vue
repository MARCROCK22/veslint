<script lang="ts">
const numbers = [3, 1, 2];
const strings = ['é', '😀'];
numbers.sort((a, b) => a > b ? 1 : -1);
</script>
<script setup lang="ts">
const sorted = numbers.toSorted((ñ, é) => { if (ñ > é) { return 1; } return -1; });
strings.sort((a, b) => a > b ? 1 : -1);
</script>
<template>
  <p :title="numbers.toSorted((a, b) => a > b ? 1 : -1)">ñ {{ numbers.toSorted((a, b) => a > b ? 1 : -1) }}</p>
  <button @click="numbers.sort((a, b) => a < b ? 1 : -1);">😀</button>
</template>
