<script lang="ts">
export async function load(url: string) {
  const response = await fetch(url);
  const decoder = new TextDecoder();
  let text = '';
  for await (const chunk of response.body!) {
    text += decoder.decode(chunk);
  }
  return text;
}
</script>

<script setup lang="ts">
const response = await fetch('/');
const decoder = new TextDecoder();
let text = '';
for await (const chunk of response.body!) {
  text += decoder.decode(chunk);
}
</script>

<template>
  <p>{{ text }}</p>
</template>
