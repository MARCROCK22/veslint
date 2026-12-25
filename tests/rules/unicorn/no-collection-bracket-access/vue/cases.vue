<script lang="ts">
const shared = new Map<string, number>();
shared['é😀'] = 1;
delete shared['a'];
</script>
<script setup lang="ts">
const seen = new Set<string>();
const read = shared['a'], has = seen['b'];
</script>
<template>
  <p :title="shared['a']">ñ {{ seen['a'] }}</p>
  <button @click="shared['a'] = 1">{{ new Map()['a'] }}</button>
</template>
