<script lang="ts">
const shared = ['a', 'b'];
for (const [index, value] of shared.entries()) console.log(value);
</script>
<script setup lang="ts">
const { items } = defineProps<{ items: string[] }>();
for (const [index, value] of shared.entries()) console.log(index, 'ñ😀');
for (const [index, value] of items.entries()) console.log(value);
</script>
<template>
  <p @click="() => { for (const [index, value] of ['a'].entries()) console.log(value); }">{{ items }}</p>
</template>
