<script lang="ts">
class OrderA {
  method() {}

  field = 1;

  // The constructor.
  constructor() {}
}
</script>
<script setup lang="ts">
class OrderB {
  method() {}

  field = 1;

  // The constructor.
  constructor() {}
}
</script>
<template>
  <button @click="() => { class Inner { method() {} field = 1; } }">a</button>
</template>
