import { postReport } from "@/lib/handlers";
import { getStore, limiter } from "@/lib/runtime";

export const runtime = "nodejs";
export const dynamic = "force-dynamic";

export async function POST(req: Request) {
  return postReport(req, { store: getStore(), limiter });
}
