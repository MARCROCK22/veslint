<template>
  <p @click="new Promise(a => { resolve = a; })">{{ promise }}</p>
</template>

<script lang="ts">
let resolveShared;
const shared = new Promise(a => {
  resolveShared = a;
});
export default { name: 'cases' };
</script>

<script setup lang="ts">
let resolve;
let reject;
const promise = new Promise((a, b) => {
  resolve = a;
  reject = b;
});
function wrapper() {
  let resolve;
  const promise = new Promise(a => { resolve = a; });
  let resolve2;
  const promise2 = new Promise(a => { resolve2 = a; });
  resolve2 = 1;
}
</script>
