export interface StorageItem<T> {
	get(): Promise<T>;
}
