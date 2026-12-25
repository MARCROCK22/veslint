<script lang="ts">
const shared = 1;
export function outer(shared: number) { return shared; }
</script>
<script setup lang="ts">
const list = [1];
const item = 1;
function inner(list: number) { return () => { const shared = list; return shared; }; }
</script>
<template>
  <button v-for="(item, list) in list" :key="item" @click="(item) => { const list = item; return list; }">{{ item }}{{ list }}</button>
  <Comp v-slot="{ item, shared }">{{ item }}{{ shared }}{{ inner(1) }}</Comp>
</template>
