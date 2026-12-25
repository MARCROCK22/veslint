<script module lang="ts">
	export const _module = 1;
	export function module_() {}
</script>

<script lang="ts">
	let { _prop, two: _two = 1, _bindable = $bindable(), ..._rest }: any = $props();
	const _a = 1, object: any = { _method() {} };
	function _function(_param: number) { return object._member; }
	class _Class { _field = 1; _method() { return this._field; } }
	let _state = $state(1);
</script>

<p title={object._member} onclick={(_event) => object._called()} bind:this={_state} {_a} {...object._spread}>{object._member}</p>
{#each object._list as { _a: _item, _b }, _index (_item)}{_item}{@const _const = object._x}{@const { _key } = _const}{/each}
{#await object._promise then _value}{_value._x}{:catch _error}{_error._x}{/await}
{#snippet _snippet(_param: number, { _key }: any, _with = 1)}{_param}{object._x}{/snippet}
{@render object._snippet(1)}
{#if object._a}{@html object._html}{:else if object.b_}{object._b}{/if}
<button onclick={function _click(_event) { const _local = _event; return _local._x; }}>a</button>
<object._Component _attribute={object._x} bind:value={object._value} let:_slot>{_slot._x}</object._Component>
