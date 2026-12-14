import { useReactTable } from '@tanstack/react-table';
import { useVirtualizer } from '@tanstack/react-virtual';
import * as virtual from '@tanstack/react-virtual';
import { useForm, useForm as useMyForm } from 'react-hook-form';
import { useForm as other } from './form';

export function Form() {
	const { watch, register } = useForm();
	const value = watch('a');
	return <input {...register('a')} value={value} />;
}
export function Member() {
	const form = useMyForm();
	return <input value={form.watch('a')} {...form.register('a')} />;
}
export function Table({ data }: any) {
	const table = useReactTable({ data });
	return <table>{table.getRowModel()}</table>;
}
export function List({ count }: any) {
	const rows = useVirtualizer({ count });
	return <ul>{rows.getVirtualItems()}</ul>;
}
export function useNamespace() {
	return virtual.useVirtualizer({});
}
export function Unused() {
	const { register, watch } = useForm();
	return <input {...register('a')} />;
}
export function useOther() {
	const form = other();
	return form.watch();
}
export function Disabled() {
	// eslint-disable-next-line react-hooks/incompatible-library
	return <i>{useReactTable({}).x}</i>;
}
