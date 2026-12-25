<script lang="ts">
export class Outer { #a = 1; }
</script>
<script setup lang="ts">
class Inner {
  // of a
  #a = 1;
  #b = 1;
  get b() { return this.#b; }
}
const inner = new Inner();
</script>
<template><button @click="() => { class T { #a = 1; } }">{{ inner.b }}</button></template>
