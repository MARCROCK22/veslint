<template>
  <p @click="window.foo()" :a="self.foo">{{ window.foo }}</p>
</template>

<script lang="ts">
window.foo;
export default { data: () => ({ window, self: self.foo, close: window.close() }) };
</script>

<script setup lang="ts">
const width = window.innerWidth;
  global.foo;
typeof window;
window.addEventListener('click', () => {});
</script>
