<script lang="ts">
export const list = [1];
if (list) if (list.length) list.pop();
</script>
<script setup lang="ts">
function run() {
  for (const x of list) { if (x) run(); }
}
</script>
<template><p @click="() => { if (list) { if (run) run(); } }" v-if="list">x</p></template>
