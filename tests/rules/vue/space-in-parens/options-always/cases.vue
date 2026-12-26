<template>
  <p>{{ fn(a) }}</p>
  <div @click="fn()" />
  <div :a="fn( b )" />
</template>

<style lang="scss">
.a {
  width: v-bind(width);
  height: v-bind( height );
  color: v-bind("fn( color )");
  margin: v-bind( 'margin');
  padding: v-bind(/* the padding */ padding /* and no more */);
  border: v-bind(
    border
  );
  top: v-bind( // the top
    top);
  left: v-bind((left));
  right: v-bind /* right */ ([right]);
}
</style>
