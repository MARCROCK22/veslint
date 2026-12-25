<template>
  <p>{{ class {}.name }}</p>
</template>
<script lang="ts">
export class First {}
</script>

<script setup lang="ts">
class Second {}
const third = new Second();
</script>
<style>p { color: red }</style>
