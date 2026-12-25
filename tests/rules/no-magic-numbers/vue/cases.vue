<script lang="ts">
export let outer = 1;
export default { data: () => ({ a: 2, b: [3] }) };
</script>
<script setup lang="ts">
const count = 4;
let other = 5 + 6;
</script>
<template>
  <button v-for="i in 7" :key="i" :tabindex="8" :title="String(9)" @click="other = 10">{{ i * 11 }}{{ 12 }}{{ -13 }}</button>
  <p v-if="count > 14" :style="{ width: 15 }" v-slot="{ a = 16 }">{{ count as 17 }}</p>
</template>
