<script lang="ts">
export const shared = new Map([[1, 'a']]);
for (const x of shared.entries()) console.log(x);
</script>
<script setup lang="ts">
const { items } = defineProps<{ items: number[] }>();
const all = [...items.values()];
</script>
<template>
  <p @click="() => { for (const x of all.values()) { shared.get(x); } }">ñ 😀 {{ [...items.values()] }}{{ [...[1].values()] }}</p>
  <i v-for="item of shared.entries()" :key="item[0]">{{ item }}</i>
</template>
