<script setup lang="ts">
const array = [1, 2, 3];
const ready = array.findLastIndex((value) => value > 1) // keep
  === -1;
</script>
<template>
  <p v-if="array.findLastIndex(value => value > 0) // keep
=== -1 || ready"></p>
  <p v-if="array.findLastIndex(value => value > 0)
=== -1 || ready">{{ array.filter(value => value)
    .length > 0 }}</p>
</template>
