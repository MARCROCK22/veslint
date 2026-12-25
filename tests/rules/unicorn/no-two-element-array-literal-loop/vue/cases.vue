<script lang="ts">
const all: unknown[] = [];
for (const item of ['ñ', '😀']) all.push(item);
</script>
<script setup lang="ts">
for (const item of [1, 2]) { all.push(item); }
for (const item of [1, 2, 3]) { all.push(item); }
</script>
<template>
  <p :title="(() => { for (const item of [1, 2]) all.push(item); })()">ñ {{ (() => { for (const item of [1, 2]) all.push(item); })() }}</p>
  <button @click="for (const item of [1, 2]) all.push(item);">😀</button>
</template>
