<script lang="ts">
export const first = new Response('a', { status: 204 });
</script>
<script setup lang="ts">
const status = 100;
let response = new Response(null, { status });
</script>
<template>
  <button @click="() => { response = new Response('a', { status: 204 }); }">a</button>
  <button @click="() => Response.redirect('/a', 200)">{{ Response.json({}, { status: 700 }) }}</button>
  <p :title="String(new Response(`a`, { status: 304 }).status)">{{ status }}</p>
</template>
