<script lang="ts">
import { b } from 'b';
export default {};
export { c } from 'b';
</script>

<script setup lang="ts">
import { a } from 'b';
import type { T } from 'b';
</script>

<template><p>{{ a }}</p></template>
