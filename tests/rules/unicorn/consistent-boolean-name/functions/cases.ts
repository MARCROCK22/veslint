declare const progress: number;
const completed = true, isCompleted = true, hasText = 'a', needsUpdate = true, needsText = 'a', didUpdate = true, didText = 'a';
const value_one = true, valueTwo = 'a', isValue = 'a', doChecks = true, doText = 'a', isType = true;
function download(showProgress = false, isLabel = 'a', needsLabel = 'a', skipped = true) {}
function ready() {
	return true;
}
function isTitle() {
	return 'a';
}
function needsTitle() {
	return 'a';
}
function useReady() {
	return true;
}
const arrow = () => true, isArrow = () => 'a', needsArrow = () => true;
const isMountedRef = useRef(true), needsMountedRef = useRef(true);
declare function useRef<T>(initial: T): { current: T };
class Task {
	completed = true;
	isText = 'a';
	needsText = 'a';
	check() {
		return progress > 1;
	}
	isCheck() {
		return 'a';
	}
	constructor(public visible: boolean, public isLabel: string) {}
}
const task = { completed: true, isText: 'a', check: () => true, isCheck() { return 'a'; } };
