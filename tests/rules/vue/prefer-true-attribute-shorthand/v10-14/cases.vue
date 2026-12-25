<template>
  <div>
    <MyComp :show="true" />
    <MyComp :show.sync="true" />
    <MyComp :show.prop="true" />
    <MyComp .show="true" />
    <MyComp v-model:show="true" />
    <MyComp v-model:show.trim="true" />
  </div>
</template>
