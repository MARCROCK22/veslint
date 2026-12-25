<script lang="ts">
export const shared = [...Iterator.from(['é😀'])];
</script>
<script setup lang="ts">
const props = defineProps<{ map: Map<string, number> }>();
const own = [...props.map.values()];
</script>
<template>
  <p :title="[...map.keys()].join()">ñ {{ [...Iterator.from(own)] }}</p>
</template>
