<script lang="ts">
const shared = new Set<string>();
if (shared.has('é😀')) shared.delete('é😀');
export const all = shared;
</script>
<script setup lang="ts">
const own = new Map<string, number>();
function remove(key: string) {
  if (own.has(key)) {
    own.delete(key);
    console.log(key);
  }
}
if (own.has('ñ')) { own.delete('ñ') }
</script>
<template>
  <p @click="() => { if (own.has('a')) own.delete('a'); }">ñ</p>
  <p @click="if (own.has('a')) { own.delete('a'); }">{{ remove('a') }}</p>
</template>
