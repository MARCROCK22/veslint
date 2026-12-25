<script lang="ts">
export const a = 1;
switch (a) { case 1: }
</script>
<script setup lang="ts">
switch (a) {
  case 1:
  // no default
}
switch (a) {
  case 1: }
</script>
<template><p @click="() => { switch (a) { case 1: } }">x</p></template>
