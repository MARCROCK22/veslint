<script module lang="ts">
	interface Resource extends Disposable { close(): void }
	declare function open(): Resource;
	declare function openPlain(): { close(): void };
	declare function use(value: unknown): void;
	const shared = open();
	try {
		use(shared);
	} finally {
		shared.close();
	}
</script>

<script lang="ts">
	const file = open();
	try {
		use(file);
	} finally {
		file.close();
	}
	function run() {
		const file = open();
		try {
			use(file);
		} catch (error) {
			use(error);
		} finally {
			file.close();
		}
		const plain = openPlain();
		try {
			use(plain);
		} finally {
			plain.close();
		}
	}
</script>

<button onclick={() => {
	const file = open();
	try {
		use(file);
	} finally {
		file.close();
	}
}}>a</button>
<div>
	<button onclick={() => { const file = open(); try { use(file); } finally { file.close(); } }}>a</button>
	<button onclick={async () => {
		const first = open();
		const second = open();
		try {
			use(first);
		} finally {
			await second.close();
			first.close();
		}
	}}>a</button>
</div>
