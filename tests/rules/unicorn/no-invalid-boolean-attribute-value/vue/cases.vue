<script lang="ts">
/* global document */
const early = document.createElement('input');
early.setAttribute('disabled', 'false');
</script>
<script setup lang="ts">
let element: HTMLInputElement = early;
const no = false;
element.setAttribute('checked', 'true');
element.setAttribute('checked', String(no));
document.querySelector('button')!.setAttribute('disabled', 'false');
</script>
<template>
  <button @click="() => element.setAttribute('disabled', 'false')">a</button>
  <button @click="() => { early.setAttribute('required', 'true'); }">a</button>
  <p>{{ element.setAttribute('disabled', 'false') }}</p>
</template>
