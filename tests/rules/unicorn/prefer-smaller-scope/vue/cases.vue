<script lang="ts">
type InModule = 1;
export function useInModule(): any { return 1 as InModule; }
</script>
<script setup lang="ts">
type Local = number;
type Template = number;
function read() { return 1 as Local; }
function both(value: any) {
  return value as Template;
}
const top = 1;
if (Math.random()) {
  read();
  both(top);
}
const shown = 'a';
if (Math.random()) {
  both(shown);
}
function inner() {
  let é;
  if (Math.random()) {
    é = read();
    return é;
  }
}
</script>
<template>
  <p @click="inner()">{{ (shown as Template) }}</p>
</template>
