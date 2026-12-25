<script setup lang="ts">
import { ref } from 'vue';
const setup = () => 1;
var hoisted = 2;
interface Shape { size: number }
const both = 1;
</script>
<script lang="ts">
type both = string;
export default setup;
export const a = hoisted, b: Shape = { size: 1 }, c: both = 'x', d = ref(0);
export const e = [both, 'ñ'];
</script>
<template><p>ñ</p></template>
