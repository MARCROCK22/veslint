<script lang="ts">
const shared = new Set(['é😀']);
export const all = shared.union(new Set(shared));
</script>
<script setup lang="ts">
const own = new Set(['a']);
const both = new Set(own.union(shared));
new Set(own).isSubsetOf(shared);
</script>
<template>
  <p :title="new Set(own.union(shared))">ñ {{ new Set(new Set(['a']).union(own)) }}</p>
</template>
