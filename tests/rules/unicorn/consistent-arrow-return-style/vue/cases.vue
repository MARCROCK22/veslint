<script lang="ts">
export const first = () => { return 'ñ'; };
export const second = () => ({
  a: 1,
});
</script>
<script setup lang="ts">
const third = (value: number) => value
  + 1;
const fourth = () =>
  third(1)
    + 2;
const fifth = () => { return { a: '😀' }; };
</script>
<template>
  <p :title="[1].map(value => { return value; }).join()">{{ [1].map(value => { return value; }) }}</p>
  <button @click="() => { return fifth(); }">{{ fourth() }}</button>
</template>
