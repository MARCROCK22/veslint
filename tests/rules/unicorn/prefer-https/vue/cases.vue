<!-- http://a.com -->
<script lang="ts">
// http://b.com
export const url = 'http://b.com:80' + '81';
</script>
<script setup lang="ts">
const other: string = 'http://c.com:80' + '/path';
</script>
<template>
  <svg xmlns="http://www.w3.org/2000/svg" xmlns:a="http://a.com"></svg>
  <a href="http://d.com:80" title='http://d.com:80' :rel="'http://e.com:80' + '81'">http://f.com:80 "http://f.com:80" http://f.com:80{{ other }}</a>
  <!-- http://g.com:80 -->
  <p>{{ `http://h.com:80${other}` }} {{ 'http://h.com:80' }}</p>
</template>
<style>
p { background: url(http://i.com:80/a.png); }
p { background: url("http://j.com:80"); }
</style>
<docs>
http://k.com
</docs>
