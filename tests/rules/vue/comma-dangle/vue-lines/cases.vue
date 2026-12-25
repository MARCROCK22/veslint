<docs>  </docs>
<template>
  <p>{{ [a, b] }}</p>
  <div :a="{
    x: 1,     y: 2
  }" />
  <div @click="fn(a, b)" :b="[1,
    2]" />
  <p>{{ { a } }}</p>
</template>
