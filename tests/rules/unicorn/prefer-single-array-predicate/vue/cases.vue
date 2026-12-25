<script lang="ts">
const items = [{ a: 1, b: 2 }];
const some = items.some(item => item.a) || items.some(item => item.b);
</script>
<script setup lang="ts">
const every = items.every(ñ => ñ.a) && items.every(ñ => ñ.b === '😀'.length);
const kept = items.every(item => item.a) || items.every(item => item.b);
</script>
<template>
  <p :title="items.some(item => item.a) || items.some(item => item.b)">ñ {{ items.some(item => item.a) || items.some(item => item.b) }}</p>
  <button @click="if (items.every(item => item.a) && items.every(item => item.b)) items.pop();">😀</button>
</template>
