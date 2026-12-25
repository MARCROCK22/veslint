<template>
  <p :a="{ 'a': 1 }">a</p>
</template>

<script lang="ts">
import { 'a' as a } from './a';
export { a as 'b' };
export * as 'c' from './a';
export default {};
</script>

<script setup lang="ts">
  import { 'd'as d } from './a' with { 'type': 'json' };
</script>
