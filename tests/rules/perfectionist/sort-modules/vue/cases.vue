<script lang="ts">
export interface Zed {}
interface Beta {}
interface Alpha {}
export default { name: 'A' }
</script>
<script setup lang="ts">
type T2 = 1;
type T1 = 2;
function b() {}
function a() {}
class D extends C {}
class C {}
</script>
<template>
  <p @click="a(); b()">{{ D }}</p>
</template>
