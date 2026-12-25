<script lang="ts">
const numbers = [3, 1, 2];
numbers.sort();
</script>
<script setup lang="ts">
const sorted = numbers.toSorted(undefined);
numbers.sort(/* é😀 */);
new Int8Array(2).sort();
</script>
<template>
  <p :title="numbers.toSorted()">ñ {{ numbers.toSorted() }}</p>
  <button @click="numbers.sort(); numbers.sort(undefined);">😀</button>
</template>
