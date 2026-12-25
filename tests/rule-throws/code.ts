export async function save_all(): Promise<void> {}

export function run(count: number): number {
  var twice = count * 2;
  save_all();
  return twice;
}

export { run as start_it };
