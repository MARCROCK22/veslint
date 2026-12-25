<template>
  <p @click="new Promise(resolve => resolve(load()))">{{ Promise.resolve().then(load) }}</p>
</template>

<script lang="ts">
declare function load(): number;
new Promise(resolve => resolve(load()));
export default { data: () => new Promise(resolve => { resolve(load()); }) };
</script>

<script setup lang="ts">
new Promise(resolve => resolve(load()));
  (new Promise(resolve => resolve(load())));
Promise.resolve().then(load);
new Promise(resolve => resolve(1));
</script>
