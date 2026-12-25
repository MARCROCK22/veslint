<script lang="ts">
export function paint(element: HTMLElement) {
  element.style.setProperty('backgroundColor', 'red');
}
</script>

<script setup lang="ts">
declare const element: HTMLElement;
element.style.setProperty('color', 'red !important');
element.style.setProperty('color', 'red', '!important');
</script>

<template>
  <p @click="element.style.setProperty('fontSize', '1px')">
    {{ element.style.setProperty('color', 'red !important') }}
  </p>
</template>
