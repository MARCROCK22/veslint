<script lang="ts">
export const first = [1].find((value) => value > 1);
</script>
<template>
  <button @click="ready
(array.findIndex(value => value > 0) < 0).valueOf()"></button>
  <button @click="ready[0]
(array.findIndex(value => value > 0) < 0) ** 2" @focus="ready
array.findIndex(value => value > 0) < 0"></button>
  <p v-for="item of (array.findIndex(value => value > 0) < 0) .valueOf() ? array : []" :key="item"></p>
</template>
<script setup lang="ts">
const ready = [true];
const array = [1, 2, 3];
const exists = array.findIndex((value) => value > 0) >= 0;
</script>
