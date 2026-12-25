<script lang="ts">
const text = 'ñ 😀';
const regexp = /a/g;
let match;
while ((match = regexp.exec(text)) !== null) console.log(match);
</script>
<script setup lang="ts">
const own = 'foo';
const pattern = /o/g;
let found;
while ((found = pattern.exec(own)) !== null) {
  console.log(found);
}
</script>
<template><p>a</p></template>
