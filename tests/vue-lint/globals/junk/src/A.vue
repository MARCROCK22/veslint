<template>
  <div>it's {{ a ? { b: 1 } : 'x' }} `fine`</div>
</template>
<script setup lang="ts">
import { x } from './x'
const only = [x]
</script>
