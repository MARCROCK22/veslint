<template lang="pug">
//- The tokenizer crashes on a text block at the top that another tag follows.
p.
  text {{ title }}
p two
</template>

<script setup lang="ts">
let title = 'Title';
</script>
