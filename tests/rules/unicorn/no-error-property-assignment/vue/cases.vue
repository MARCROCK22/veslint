<script lang="ts">
const errorA = new Error('a');
errorA.name = 'b';
let lateA;
{
  lateA = new Error('a');
  lateA.name = 'in the block';
}
lateA.name = 'after the block';
function failA() {
  const error = new TypeError('a');
  error.stack = 'b';
  throw error;
}
</script>
<script setup lang="ts">
const errorB = new Error('a');
errorB.name = 'b';
function failB() {
  const error = new TypeError('a');
  error.stack = 'b';
  throw error;
}
</script>
<template>
  <button @click="() => { const error = new Error('a'); error.name = 'c'; throw error; }">a</button>
</template>
