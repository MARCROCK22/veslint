<template>
  <div>
    <p :[foo]="'bar'" />
    <p v-bind:[`foo`]="'bar'" />
    <p :foo="'bar'" />
    <p v-bind="'bar'" />
  </div>
</template>
