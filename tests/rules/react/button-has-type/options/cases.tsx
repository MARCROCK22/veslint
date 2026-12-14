export const a = <button type="reset">Send</button>;
export const b = <button type="submit">Send</button>;
export const c = <button type={a ? 'reset' : 'button'}>Send</button>;
