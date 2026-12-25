<script module lang="ts">
	export const some_module = 1;
	import { module_import } from './module';
</script>

<script lang="ts">
	import { Some_component, some_action, some_store, some_transition } from './module';
	let { some_prop, some_two: some_three = 1, bindable_prop = $bindable(), ...rest_props }: any = $props();
	const some_name = 1, some_object: any = { some_key: 1, some_name };
	function some_function(some_param: number) { return some_param + $some_store + module_import; }
	let some_element = $state(), some_value = $state(''), bound_value = $state('');
	$some_store = undeclared_name;
	label_name: for (;;) break label_name;
</script>

<p title={String(some_name)} some_attribute="x" onclick={() => some_function(1)} bind:this={some_element} {some_value} {...rest_props}>{some_name}{some_prop}{some_three}{some_object.some_key}</p>
<input bind:value={some_value} class:some_class={some_name} style:some_style={some_value} use:some_action={some_value} transition:some_transition />
<Some_component bind:bound_value on:some_event={some_function} snake_prop={bindable_prop} let:slot_value>{slot_value}</Some_component>
<Undeclared_component />
<some_object.some_member />
{#each [1] as some_item, some_index (some_index)}{some_item}{@const some_const = some_item}{some_const}{/each}
{#each [{ some_a: 1 }] as { some_a, some_b: some_c = some_name }}{some_a}{some_c}{/each}
{#await Promise.resolve(1) then some_value}{some_value}{:catch some_error}{some_error}{/await}
{#snippet some_snippet(some_param: number, { snippet_key }: any)}{some_param}{snippet_key}{/snippet}
{@render some_snippet(1, some_object)}
{#if some_name}{@html some_object.some_html}{:else if undeclared_name}{undeclared_name}{/if}
<button onclick={(some_event) => { const some_local = some_event, { some_nested } = some_local; some_object.written_key = 1; return some_nested; }}>a</button>
{#key some_name}{@debug some_name}{/key}
