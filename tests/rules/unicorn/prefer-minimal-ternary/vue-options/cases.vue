<script setup lang="ts">
type Box = { x: number; y: number; m(n: number): number };
const { test, box, other } = defineProps<{ test: boolean; box: Box; other: Box }>();
</script>
<template>
  <p :title="test ? box.x : box.y">{{ test ? box.x : box.y }}{{ test ? box.x : other.x }}</p>
  <p>{{ (test ? box.m : other.m)(1) }}{{ (test ? box.x : box.y) as number }}{{ `${test ? box.x : box.y}` }}</p>
  <p>{{ test ? box.m(1) : other.m(1) }}{{ typeof (test ? box.x : other.x) }}</p>
  <p>{{ test ? object.first : object.second }}</p>
  <div :value="test ? object.first : object.second" />
  <div :value="test ? object.first() : object.second()" />
</template>
