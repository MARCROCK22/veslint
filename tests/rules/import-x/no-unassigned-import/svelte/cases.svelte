<script module lang="ts">
	declare function require(name: string): any;
	declare function load(): Promise<number>;
	declare class Foo {
		constructor(n?: number);
		name?: string;
		run(): void;
		get(): Foo;
	}
	require('module');
</script>

<script lang="ts">
	const list = [1, 2];
	const foo = new Foo();
	let n = $state(0);
	require('instance');
	const kept = require('kept');
</script>

<!-- What would be a statement of its own in a script is an expression of the template. -->
{require('a')}
{(require('b'))}
{@html require('c')}
<p title={require('d')} {...require('e')}>{kept}{n}</p>
{#if require('f')}{require('g')}{/if}
{#each list as item (item)}{require('h')}{item}{/each}
{#key require('i')}{require('j')}{/key}
{new Foo()}
{new Foo().run()}
{load()}
{load().then(value => value + 1)}
{load().then(value => { console.log(value); })}
{Promise.all([load()])}
{foo.run()}
{foo.get()}
{void foo.run()}
{void load()}
{delete foo.name}
{list.map(item => item * 2)}
{list.sort()}
{list.forEach(item => { console.log(item); })}
{n++}
{(n = 2)}
{n += 2}
{n && foo.run()}
{n ? foo.run() : load()}
{(n, foo.run())}
{'use strict'}
{'text'}
{`text`}
{(/a/u).test('a')}
{Symbol('a')}
{() => load()}
{() => { require('k'); }}
{typeof n}
{n === 1}
{import('l')}
{foo!}
{foo as Foo}
{!function () { foo.run(); }()}
{(() => { foo.run(); })()}
<button onclick={() => { require('m'); }} onfocus={() => require('n')}>b</button>
<button onclick={() => new Foo()} onfocus={async () => { load(); }}>b</button>
