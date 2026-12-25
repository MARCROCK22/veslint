<script lang="ts">
export function outside() {
  return Promise.resolve(1);
}
</script>
<script setup lang="ts">
export function declared() {
  return Promise.resolve(1);
}
export /* comment */ function commented() {
  return Promise.resolve(2);
}
export const arrow = () => Promise.resolve(3);
function local() {
  return Promise.resolve(4);
}
</script>
<template><p>{{ local }}</p></template>
