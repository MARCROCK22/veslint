<script lang="ts">
export function shared(array: number[]) {
  for (const x of array.map((value) => value + 1)) console.log(x);
}
</script>
<script setup lang="ts">
const { items } = defineProps<{ items: number[] }>();
for (const x of items.filter(Boolean)) console.log(x);
</script>
<template>
  <p @click="() => { for (const x of items.map((value) => value)) { shared([x]); } }">ñ 😀</p>
  <i v-for="item of items.map((value) => value)" :key="item">{{ item }}</i>
</template>
