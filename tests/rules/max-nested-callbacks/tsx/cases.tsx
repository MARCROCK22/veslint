declare const call: any;
export const x = call(() => <p onClick={() => call(() => <b>{call(function () {})}</b>)} />);
