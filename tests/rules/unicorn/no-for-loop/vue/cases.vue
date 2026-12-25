<script lang="ts">
export function shared(array: number[]) {
  for (let i = 0; i < array.length; i++) {
    console.log(array[i]);
  }
}
</script>
<script setup lang="ts">
const { items } = defineProps<{ items: number[] }>();
for (let i = 0; i < items.length; i++) {
  const item = items[i];
  console.log(i, item);
}
</script>
<template>
  <p @click="() => { for (let i = 0; i < items.length; i++) { shared([items[i]]); } }">ñ 😀</p>
</template>
