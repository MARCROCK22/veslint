<script lang="ts">
const shared = new Map([['é😀', 1]]);
if (shared.has('ñ')) {
  const value = shared.get('ñ');
  console.log(value);
}
export const all = shared;
</script>
<script setup lang="ts">
const own = new Map([['a', 'b']]);
if (own.has('a')) {
  const text = own.get('a');
  console.log(text);
}
function read(key: string) {
  if (own.has(key)) {
    const text = own.get(key)!;
    console.log(text);
  }
}
</script>
<template>
  <p @click="() => { if (own.has('a')) { const x = own.get('a'); read(x!); } }">ñ {{ read('a') }}</p>
</template>
