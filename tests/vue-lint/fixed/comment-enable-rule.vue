<template>
  <!-- eslint-disable -->
  <div v-html="a" foo-Bar=1 ></div>
  <!-- eslint-enable vue/no-v-html -->
  <div v-html="a" foo-Bar=1 ></div>
  <!-- eslint-disable-next-line vue/no-v-html -->
  <div v-html="a" foo-Bar=1 ></div>
  <!-- eslint-disable -->
  <div v-html="a" foo-Bar=1 ></div>
  <!-- eslint-enable vue/no-v-html, vue/html-quotes -->
  <div v-html="a" foo-Bar="1" ></div>
  <!-- eslint-disable vue/no-v-html -->
  <div v-html="a" foo-Bar="1" ></div>
  <!-- eslint-enable -->
  <div
    foo-Bar="1"
    v-html="a"
  />
  <!-- eslint-enable vue/no-v-html -->
  <!-- eslint-disable -->
  <div v-html="a" foo-Bar=1 ></div>
</template>

<script setup lang="ts">
const a = "x";
</script>
