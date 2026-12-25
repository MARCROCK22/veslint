<script lang="ts">
const metaData = 1;
export default { name: 'CallBack', data: () => ({ metaData }) };
</script>

<script setup lang="ts">
const props = defineProps<{ passWord: string }>();
const userName = 1, webSite = 2, vFeedBack = {};
let toolTip = 1;
function callBack(payLoad: number) { return payLoad; }
console.log(webSite, props);
</script>

<template>
	<p v-feed-back :title="userName" @click="callBack(1)" ref="toolTip">{{ userName }}</p>
	<p v-for="(subMenu, keyFrame) in [1]" :key="keyFrame" @click="(webHook) => webHook">{{ subMenu }}</p>
	<p #default="{ sideBar }">{{ sideBar }}</p>
	<p @click="() => { const downLoad = 1; return downLoad; }" :user-name="{ userName: 1 }" />
</template>
