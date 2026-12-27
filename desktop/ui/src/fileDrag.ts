import type { Command } from "./host";
/** A file goes with the pointer, to a page, a folder or another program: the engine's own drag, the page has no way to. `picture`:
    what goes along with it, its corners `corner` round. `asks`: what the shell is told, none for a file that is no longer there. */
export function takesFile(event: DragEvent, picture: Element | null, corner: number, send: (c: Command) => void, asks?: Command) {
  event.preventDefault();
  if (!asks) return;
  const { x, y, width, height } = (picture ?? (event.currentTarget as Element)).getBoundingClientRect();
  send({ do: "dragFrom", at: [[x, y, width, height]], corner });
  send(asks);
}
