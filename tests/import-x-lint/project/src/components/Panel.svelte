<script module lang="ts">
	import { start } from '../app';
	import * as api from '../api';
	export const shared = [start, api.missing];
	export const shared2 = 1;
</script>

<script lang="ts">
	import Counter from './Counter.vue';
	import { old } from '../old';
	import { missing } from '../types';
	import type { User } from '../types';
	const legacy = require('../legacy.js');
	let { user }: { user: User } = $props();
	const load = () => import('./Plain.vue');
	old();
	import '../side';
</script>

<Counter {user} {missing} onclick={load} {legacy} />
