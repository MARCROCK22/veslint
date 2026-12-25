export {};
declare const records: { name: string; label?: string; active: boolean | null }[], bits: (0 | 1)[];
records.some(record => !!record.name);
records.some(record => !!record.label);
records.filter(record => !!record.active);
records.filter((record): boolean => !!record.active);
bits.filter(value => !!value);
bits.filter(value => Boolean(value === 1));
bits.find(value => !!value);
