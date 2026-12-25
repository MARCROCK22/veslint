<template>
  <div id="root" :class="kind">
    <!-- a comment -->
    <p v-for="item in list">{{ item }}</p>
  </div>
</template>

<script setup lang="ts">
const kind = 'a', list = [1, 2];
</script>
