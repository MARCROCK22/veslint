export {};

declare const URL: { new (input: string): { href: string }; canParse(input: string): boolean };
declare const input: string;

export function valid(): boolean {
  try {
    new URL(input);
    return true;
  } catch {
    return false;
  }
}
