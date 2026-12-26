<template>
  <p>{{ fn( a ) }}</p>
  <div @click="fn( )" />
</template>

<style>
.a {
  width: v-bind((width));
  height: v-bind( (height) );
  color: v-bind( color );
}
</style>
