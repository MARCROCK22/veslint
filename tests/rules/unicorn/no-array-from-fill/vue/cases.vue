<script lang="ts">
const zeros = Array.from({length: 3}).fill(0);
</script>
<script setup lang="ts">
const ones = Array.from({'length': 3}).fill('é😀');
</script>
<template>
  <p :title="Array.from({length: 2}).fill(1)">ñ {{ Array.from({length: 2}).fill(1) }}</p>
  <button @click="zeros.push(Array.from({length: 2}).fill(1));">😀</button>
</template>
