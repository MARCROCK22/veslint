<script lang="ts">
const values = [[[1]], [[2]]];
values.flat(2);
</script>
<script setup lang="ts">
const names = [[['é']], [['😀']]];
const flat = names.flat(/* ñ */ 2).flat();
const flatter = names.flat(3);
</script>
<template>
  <p :title="names.flat(2)">ñ {{ names.flat(2) }}</p>
  <button @click="values.flat(2);">😀</button>
</template>
