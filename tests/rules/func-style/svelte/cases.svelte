<script module lang="ts">
	export function exported() {}
	export const exportedArrow = () => {};
	function overload(a: string): void;
	function overload(a: any) {}
	export function exportedOverload(a: string): void;
	export function exportedOverload(a: any) {}
</script>

<script lang="ts">
	const arrow = () => {}, withThis = () => this, expression = function () {}, typed: () => void = () => {};
	function declared() {}
	function overload(a: any) {}
	export const exportedInstance = () => {};
	export function exportedFunction() {}
</script>

<button onclick={() => { const inTemplate = () => {}; function f() {} const g = function () {}; const h = () => this; }}>a</button>
{#each [1] as item}{@const inConst = () => item}{@const inConstFunction = function () { return item; }}{inConst()}{/each}
{#snippet row(a = () => {})}{@const inSnippet = () => { function deep(): any { return this; } return deep; }}{inSnippet()}{/snippet}
{@render row()}
{#if (() => { function inIf() {} return true; })()}a{/if}
