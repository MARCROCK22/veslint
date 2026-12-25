<script setup lang="ts">
let a = 1, b = 2;
const c = (a = b);
a = b = 3;
</script>
<template>
  <p @click="a = b = 1" :title="(a = b = 2)">{{ c }}</p>
</template>
