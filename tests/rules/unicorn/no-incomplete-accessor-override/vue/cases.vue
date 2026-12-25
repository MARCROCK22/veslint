<script lang="ts">
class BothA { get value() { return 1; } set value(value) {} }
class GetterA extends BothA { get value() { return 2; } }
</script>
<script setup lang="ts">
class BothB { get value() { return 1; } set value(value) {} }
class GetterB extends BothB { get value() { return 2; } }
</script>
<template>
  <button @click="() => { class Inner extends BothB { set value(value: number) {} } }">a</button>
</template>
