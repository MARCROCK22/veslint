interface Custom {
  b: string;
  clickHandler?: string;
  onClick(): void;
  created: Date;
  at: Date;
  handler: string;
  updatedAt: Date;
  onAbort: () => void;
}
