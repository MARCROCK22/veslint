<script lang="ts">
const emojis = ['é😀'];
const letters = ['ñ'];
for (let i = 0; i < Math.min(emojis.length, letters.length); i++) { console.log('é😀', emojis[i], letters[i]); }
export { emojis, letters };
</script>
<script setup lang="ts">
const props = defineProps<{ names: string[]; scores: number[] }>();
const { names, scores } = props;
function print() {
  const length = Math.min(names.length, scores.length);
  for (let index = 0; index < length; index++) {
    console.log(names[index], scores[index]);
  }
}
</script>
<template>
  <p @click="for (let i = 0; i < Math.min(names.length, scores.length); i++) { print(names[i], scores[i]); }">ñ</p>
</template>
