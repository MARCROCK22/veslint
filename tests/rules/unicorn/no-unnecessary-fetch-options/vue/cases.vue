<script lang="ts">
/* global fetch, Request */
export const first = fetch('a', {});
</script>
<script setup lang="ts">
const url: string = 'a';
let known = new Request(url, {
  method: 'GET',
  cache: 'reload',
});
const load = () => fetch(known, { method: 'GET' });
const again = () => fetch(url, { method: 'GET', cache: 'reload' });
</script>
<template>
  <button @click="fetch(url, {})">a</button>
  <button @click="() => fetch(url, { method: 'GET' })">a</button>
  <button @click="() => { load(); again(); }">{{ fetch(known, { body: undefined }) }}</button>
</template>
