// Reported: every method has a replacement.
export const all = {
	first() {
		return 1;
	},
	value: 1,
	arrow: () => 1,
	get getter() {
		return this;
	},
	second() {
		return { nested() { return 2; } };
	},
};

// Reported without a fix: a comment in one of them.
export const commented = {
	first() {
		return 1;
	},
	second() {
		return 2; // Why.
	},
};

// Not reported: one of them has no replacement.
export const mixed = {
	first() {
		return 1;
	},
	second() {
		return this;
	},
};
export const generic = {
	first() {
		return 1;
	},
	second<T>(value: T) {
		return value;
	},
};
export const spread = { ...all, ...mixed };
