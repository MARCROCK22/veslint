<template>
  <div class="x" :id="count">{{ count }} the type system</div>
</template>
<script setup lang="ts">
const count = 'a'
const onlyA = 1
;`${{ v: [count] }}`;
;`${{ v: [onlyC] }}`;
</script>
