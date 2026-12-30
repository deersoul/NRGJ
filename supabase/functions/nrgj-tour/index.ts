import { createHandler } from "./handler.mjs";
import groups from "./places.json" with { type: "json" };

const types = new Map<string, string>();
for (const [kind, ids] of Object.entries(groups)) {
  for (const id of ids) types.set(String(id), kind);
}
Deno.serve(createHandler(types, Deno.env.get("NRGJ_TOUR_API_KEY")));
