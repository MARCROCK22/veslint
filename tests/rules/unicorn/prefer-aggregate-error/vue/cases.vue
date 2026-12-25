<script lang="ts">
declare function errorsA(): Error[];
function throwA(errors: Error[]) {
  if (errors.length > 0) { throw new Error('failed'); }
}
</script>
<script setup lang="ts">
declare function errorsB(): Error[];
function throwB(errors: Error[]) {
  if (errors.length > 0) { throw new Error('failed'); }
}
</script>
<template>
  <button @click="() => { const errors = errorsB(); if (errors.length > 0) { throw new Error('c'); } }">a</button>
</template>
