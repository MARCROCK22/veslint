<script lang="ts">
const locale = 'en';
export const price = new Intl.NumberFormat(locale, {styel: 'percent'});
export const day = new Date().toLocaleDateString(locale, {timeStyle: 'short'});
</script>

<script setup lang="ts">
const names = new Intl.DisplayNames('en', {style: 'long'} as any);
const total = (12.5).toLocaleString('en', {maximumFractionDigits: 1, minimumFractionDigits: 2});
</script>

<template>
  <p>{{ new Intl.NumberFormat('en', {styel: 'percent'}).format(total) }}</p>
  <p :title="new Date().toLocaleDateString('en', {timeStyle: 'short'})">{{ names }}</p>
</template>
