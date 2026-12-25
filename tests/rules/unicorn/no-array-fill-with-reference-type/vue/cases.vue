<script lang="ts">
const shared = {a: 1};
const filled = new Array<unknown>(3).fill(shared);
filled.fill(0);
</script>
<script setup lang="ts">
const pattern = /é😀/g;
const again = new Array<unknown>(3).fill(pattern);
again.fill([]);
</script>
<template>
  <p :title="again.fill({})">ñ {{ again.fill({}) }}</p>
  <button @click="filled.fill([]);">😀</button>
</template>
