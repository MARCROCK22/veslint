<script lang="ts">
export function reset(element: HTMLElement) {
  element.style.transition = 'all 1s';
}
</script>

<script setup lang="ts">
import { ref } from 'vue';

const box = ref<HTMLElement>();
declare const element: HTMLElement;

element.style.setProperty('transition', 'all');
box.value!.style.transition = 'all';
</script>

<template>
  <div ref="box" style="transition: all" :style="{ transition: 'all' }" @click="element.style.transition = 'all'">
    {{ element.style.setProperty('transition', 'all') }}
  </div>
</template>
