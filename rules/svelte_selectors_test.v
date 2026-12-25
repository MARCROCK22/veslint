module rules

import svelte

// The nodes ESLint 10.17.0 gives no-restricted-syntax for a selector on a component parsed by
// svelte-eslint-parser 1.13.0, by their text.

const svsel_source = '<script lang="ts">
	let a = 1;
	a;
	f(a);
	\$: b = a;
</script>
<!-- note -->
<button class="x" id="y" on:click={() => f(a)}>{@html a}</button>
{#if a}<br />{/if}
<input bind:value={() => a, (v) => f(v)} />
<hr on:click|once|preventDefault={f} />
'

const svsel_cases = {
	'Program > ExpressionStatement':                       []string{}
	'SvelteScriptElement > ExpressionStatement':           ['a;', 'f(a);']
	'ExpressionStatement + ExpressionStatement':           ['f(a);']
	'SvelteScriptElement > :first-child':                  ['let a = 1;']
	'SvelteReactiveStatement':                             ['\$: b = a;']
	'LabeledStatement':                                    []string{}
	'Program CallExpression':                              ['f(a)', 'f(a)', 'f(v)']
	'SvelteElement CallExpression':                        ['f(a)', 'f(v)']
	'SvelteMustacheTag[kind="raw"]':                       ['{@html a}']
	'SvelteMustacheTag > Identifier':                      ['a']
	'Identifier[parent.type="SvelteIfBlock"]':             ['a']
	'SvelteElement[name.name="br"]':                       ['<br />']
	'SvelteElement[startTag.selfClosing=false]':           [
		'<button class="x" id="y" on:click={() => f(a)}>{@html a}</button>',
	]
	'SvelteElement:has(SvelteMustacheTag)':                [
		'<button class="x" id="y" on:click={() => f(a)}>{@html a}</button>',
	]
	'SvelteAttribute:nth-child(2)':                        ['id="y"']
	'SvelteAttribute ~ SvelteDirective':                   ['on:click={() => f(a)}']
	'SvelteDirective[kind="Binding"] > :expression':       ['() => a, (v) => f(v)']
	'SvelteDirectiveKey[modifiers.length=0]':              ['on:click', 'bind:value']
	'SvelteDirectiveKey[modifiers.1="preventDefault"]':    ['on:click|once|preventDefault']
	'SvelteDirectiveKey[modifiers="once,preventDefault"]': ['on:click|once|preventDefault']
	'SvelteDirectiveKey[modifiers=/once/]':                []string{}
	'SequenceExpression':                                  []string{}
	'SvelteHTMLComment[value=/note/]':                     ['<!-- note -->']
	'SvelteIfBlock[else=null]:exit':                       ['{#if a}<br />{/if}']
}

fn test_svelte_selectors() {
	parsers := svelte.new_parsers()!
	doc := svelte.parse_svelte_options(svsel_source, parsers, svelte.ParseOptions{})!
	steps := sv_steps_from(doc, sv_snode_ref(0))
	for selector, want in svsel_cases {
		mut got := []string{}
		for m in svelte_selector_matches(doc, steps, [selector])! {
			got << if m.node.es {
				svsel_source[doc.es.nodes[m.node.idx].start..doc.es.nodes[m.node.idx].end]
			} else {
				svsel_source[doc.nodes[m.node.idx].start..doc.nodes[m.node.idx].end]
			}
		}
		assert got == want, selector
	}
}
