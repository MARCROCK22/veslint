<template>
  <div>
    <MyComp :innerHtml.prop="a" />
    <MyComp :innerHtml.attr="a" />
    <MyComp .innerHtml="a" />
    <MyComp :innerHtml.camel="a" />
    <MyComp v-bind:innerHtml.prop.sync="a" />
    <MyComp v-model:innerHtml.trim="a" />
    <MyComp :innerHtml="a" />
  </div>
</template>
