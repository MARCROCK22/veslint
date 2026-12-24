<template>
  <div>
    <slot />
    <slot name="foo" />
  </div>
</template>
<script setup lang="tsx">
defineSlots<{ foo(): any }>()
</script>
