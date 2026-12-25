<script lang="ts">
const list: number[] = [];
list.push(1);
</script>
<script setup lang="ts">
list.push(2);
list.push(3);
</script>
<template>
  <button @click="list.push(4); list.push(5)">{{ list.push(6) }}</button>
</template>
