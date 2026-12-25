<template>
  <p @click="() => { using file = open(); return file; }">a</p>
</template>

<script lang="ts">
declare function open(): Disposable;
using shared = open();
export const kept = shared;
export default { data() { using file = open(); return { file }; } };
</script>

<script setup lang="ts">
using file = open();
function run() {
  using file = open();
  return () => file;
}
const other = () => { return file; };
</script>
