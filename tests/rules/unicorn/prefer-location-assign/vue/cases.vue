<script lang="ts">
export const go = (url: string) => { location.href = url; };
</script>
<script setup lang="ts">
const url = '/a';
location.href = url;
window.location.href = url;
const target = location;
target.href = url;
</script>
<template>
  <button @click="location.href = url">a</button>
  <button @click="() => { location.href = url; }">{{ location.href = url }}</button>
</template>
