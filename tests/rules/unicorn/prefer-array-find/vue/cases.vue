<script lang="ts">
const shared = [1, 2, 3];
export const inModule = shared.filter(value => value > 1)[0];
</script>
<script setup lang="ts">
const items = shared.filter(value => value > 1);
const first = items[0];
const [second] = shared.filter(value => value === 2);
const last = shared.filter(value => value > 1).pop();
</script>
<template>
  <p :title="String(shared.filter(value => value > 1)[0])">ñ 😀 {{ first }}{{ second }}{{ last }}{{ shared.filter(value => value > 1)[0] }}</p>
</template>
