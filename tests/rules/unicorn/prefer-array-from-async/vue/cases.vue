<script lang="ts">
declare const stream: AsyncIterable<number>;
export async function inModule() {
  const all = [];
  for await (const element of stream) all.push(element);
  return all;
}
</script>
<script setup lang="ts">
const values = [];
for await (const element of stream) values.push(element);
const words = [];
for (const element of 'ñ😀') words.push(await Promise.resolve(element));
</script>
<template>
  <p @click="async () => { const all = []; for await (const element of stream) all.push(element); }">{{ values }}{{ words }}</p>
</template>
