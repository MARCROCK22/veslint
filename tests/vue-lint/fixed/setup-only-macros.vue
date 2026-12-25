<script setup lang="ts">
const properties = defineProps<{"count"?: number;
"title": string }>();
const emit = defineEmits(["close"]);
const local = properties.title;
function close () {

  emit("close");

}
</script>

<template>
  <button @click="close">
    {{ local }}
  </button>
</template>
