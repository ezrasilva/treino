import { buildMcpHandler, protectedMcp } from "@/lib/mcp";
import { getStore } from "@/lib/runtime";

export const runtime = "nodejs";
export const dynamic = "force-dynamic";
export const maxDuration = 60;

// Endpoint MCP para o Claude: /api/mcp (Streamable HTTP), sempre com o token do conector.
const handler = protectedMcp((req) => buildMcpHandler(getStore())(req));

export { handler as GET, handler as POST, handler as DELETE };
