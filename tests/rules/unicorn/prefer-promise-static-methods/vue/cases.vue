<template>
  <p @click="new Promise(resolve => resolve(1))">{{ new Promise(resolve => resolve(1)) }}</p>
</template>

<script lang="ts">
const known = 1;
new Promise(resolve => resolve(known));
export default { data: () => new Promise(resolve => { resolve(1); }) };
</script>

<script setup lang="ts">
declare const value: number;
new Promise(resolve => resolve(1));
  new Promise((resolve, reject) => reject(value));
new Promise(resolve => resolve(known));
new Promise(resolve => resolve(value));
</script>
