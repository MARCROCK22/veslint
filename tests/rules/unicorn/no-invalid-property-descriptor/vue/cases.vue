<script lang="ts">
Object.defineProperty({}, 'a', { get() { return 1; }, value: 1 });
Object.defineProperties({}, { b: { enumerable: 'yes', get: 1 } as any });
</script>
<script setup lang="ts">
Object.defineProperty({}, 'a', { get() { return 1; }, value: 1 });
Object.defineProperties({}, { b: { enumerable: 'yes', get: 1 } as any });
</script>
<template>
  <button @click="() => { Object.defineProperty({}, 'c', { get() { return 1; }, writable: true }); }">a</button>
</template>
