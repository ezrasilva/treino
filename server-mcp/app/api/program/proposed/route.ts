import { getProposed } from "@/lib/handlers";
import { getStore, limiter } from "@/lib/runtime";

export const runtime = "nodejs";
export const dynamic = "force-dynamic";

export async function GET(req: Request) {
  return getProposed(req, { store: getStore(), limiter });
}
