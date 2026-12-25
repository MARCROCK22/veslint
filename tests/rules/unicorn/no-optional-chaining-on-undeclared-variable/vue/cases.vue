<template>
  <p @click="missing?.a" :a="missing?.()">{{ missing?.b }}</p>
</template>

<script lang="ts">
missing?.a;
shared?.a;
const shared: any = 1;
export default { data: () => ({ a: missing?.a, b: inSetup?.a }) };
</script>

<script setup lang="ts">
const inSetup: any = 1;
missing.a?.b;
shared?.a;
defineProps?.({});
defineOther?.();
$ref?.(1);
</script>
