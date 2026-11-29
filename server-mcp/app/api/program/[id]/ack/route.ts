import { postAck } from "@/lib/handlers";
import { getStore, limiter } from "@/lib/runtime";

export const runtime = "nodejs";
export const dynamic = "force-dynamic";

export async function POST(req: Request, ctx: { params: Promise<{ id: string }> }) {
  const { id } = await ctx.params;
  return postAck(req, id, { store: getStore(), limiter });
}
