<script setup lang="ts">
const props = defineProps<{"count"?: number;"title": string; }>();
const emit = defineEmits(["close"]);
const local = props.title;
function close () {

  emit("close");

}
</script>

<template>
  <button @click="close">
    {{ local }}
  </button>
</template>
