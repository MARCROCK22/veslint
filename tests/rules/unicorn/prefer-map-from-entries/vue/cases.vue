<script lang="ts">
const shared = Object.fromEntries([['é😀', 1]]);
export const read = () => shared['é😀'];
</script>
<script setup lang="ts">
const own = Object.fromEntries(Object.entries({ñ: 1}));
const value = own.ñ;
const inTemplate = Object.fromEntries([['a', 1]]);
const value2 = inTemplate.a;
</script>
<template>
  <p :title="inTemplate.a">ñ {{ Object.keys(inTemplate) }}</p>
</template>
