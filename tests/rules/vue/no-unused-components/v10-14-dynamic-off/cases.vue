<template>
  <div>
    <my-comp />
    <OtherComp />
    <under_score />
    <component :is="`in-template`" />
    <component :is="'by-is'" />
    <component :is="null" />
    <component :is="12" />
    <component :is="`a${b}`" />
  </div>
</template>
<script lang="ts">
export default {
  components: {
    MyComp,
    myComp,
    'my-comp': x,
    otherComp: x,
    OtherComp,
    'other-comp': x,
    underScore: x,
    UnderScore: x,
    under_score: x,
    Under_score: x,
    InTemplate: x,
    ByIs: x,
    never: x,
  }
}
</script>
