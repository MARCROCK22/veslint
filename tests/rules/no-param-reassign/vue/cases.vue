<script setup lang="ts">
function f(a: any) {
  a = 1;
  return a;
}
</script>
<template>
  <p v-for="item in [1]" @click="(event: any) => (event = f(item))">{{ ((x: any) => (x = 1))(1) }}</p>
  <Child v-slot="{ slot }"><i @click="slot = 1" /></Child>
</template>
