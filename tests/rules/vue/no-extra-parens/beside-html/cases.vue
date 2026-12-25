<script setup lang="ts">
const props = defineProps<{ a: boolean; b: boolean; c: boolean; g: () => boolean }>();
</script>

<template>
  <p>{{(a&&b)||c}} {{(a)}} {{('x')+(a)}} {{(`x`)||(.5)}} {{(.5)+(a)}} {{(/* c */a)}} {{(a/* c */)}}</p>
  <p>{{ (a&&b)||c }}{{c||(a&&b)}}{{c||(a&&b) }}{{ (a)||(b)}}{{(-1)}}{{([a])}}{{({ a })}}</p>
  <div v-if=(a&&b)||c />
  <div v-if=(a)><p v-if=((b))>x</p></div>
  <div :a=(b) :b='(b)' :c="(b)" />
  <div :a="(b)||(c)" @click=(g)() />
  <div :a=c||(b)>{{(props.a)}}</div>
  <div :a=c||(b) :b='c||(b)' :c="c||(b)" />
</template>
