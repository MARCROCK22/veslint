<script lang="ts">
const values = [3, 1, 2];
const minimum = values.sort((a, b) => a - b)[0];
</script>
<script setup lang="ts">
const numbers: number[] = [3, 1, 2];
const maximum = numbers.toSorted((a, b) => a - b).at(-1);
const text = 'é😀' + numbers.toSorted((a, b) => b - a)[0];
const words = ['a', 'b'];
const word = words.sort((a: any, b: any) => a - b)[0];
</script>
<template>
  <p :title="numbers.toSorted((a, b) => a - b)[0]">ñ {{ numbers.toSorted((a, b) => a - b)[0] }}</p>
  <button @click="values.push(numbers.sort((a, b) => a - b)[0]);">😀</button>
</template>
