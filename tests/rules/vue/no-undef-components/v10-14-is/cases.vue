<template>
  <div>
    <component :is="'Missing'" />
    <component :is="`Missing`" />
    <component :is="`a${b}`" />
    <component :is="1" />
    <component :is="null" />
    <component :is="true" />
    <component :is="'Known'" />
    <component v-is="'Missing'" />
    <component v-is="`known`" />
  </div>
</template>
<script lang="ts">
export default { components: { Known } }
</script>
