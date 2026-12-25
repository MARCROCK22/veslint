<script lang="ts">
export function shared(array: number[]) {
  for (const x of array.length > 1 ? array : []) console.log(x);
}
</script>
<script setup lang="ts">
const { items } = defineProps<{ items: number[] }>();
for (const x of items ?? []) console.log(x);
</script>
<template>
  <p @click="() => { for (const x of items ?? []) { shared([x]); } }">ñ 😀</p>
  <i v-for="item of items ?? []" :key="item">{{ item }}</i>
</template>
