// Recebe os avisos (webhook) do Hotmart e libera ou bloqueia o acesso do aluno.
// Configure no Hotmart: Ferramentas > Webhook > URL desta função, versão 2.0.0.
// Segredo HOTMART_HOTTOK (o "hottok" mostrado pelo Hotmart) em Edge Functions > Secrets.
import { createClient } from "npm:@supabase/supabase-js@2";

const LIBERA = new Set(["PURCHASE_APPROVED", "PURCHASE_COMPLETE"]);
const BLOQUEIA: Record<string, string> = {
  PURCHASE_CANCELED: "cancelada",
  PURCHASE_REFUNDED: "reembolsada",
  PURCHASE_CHARGEBACK: "reembolsada",
  PURCHASE_PROTEST: "reembolsada",
  PURCHASE_EXPIRED: "cancelada",
  PURCHASE_DELAYED: "atrasada",
  SUBSCRIPTION_CANCELLATION: "cancelada",
};

Deno.serve(async (req) => {
  if (req.method !== "POST") return new Response("ok");

  const hottok = Deno.env.get("HOTMART_HOTTOK");
  if (!hottok || req.headers.get("x-hotmart-hottok") !== hottok) {
    return new Response("unauthorized", { status: 401 });
  }

  let body: any;
  try { body = await req.json(); } catch { return new Response("bad json", { status: 400 }); }

  const evento: string = body?.event ?? "";
  const d = body?.data ?? {};
  const email: string | undefined =
    (d.buyer?.email ?? d.subscriber?.email ?? "").toLowerCase().trim() || undefined;

  const db = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
  await db.from("hotmart_eventos").insert({ evento, email, payload: body });

  if (!email) return new Response("sem e-mail", { status: 200 });

  let status: string | null = null;
  if (LIBERA.has(evento)) status = "ativa";
  else if (BLOQUEIA[evento]) status = BLOQUEIA[evento];
  if (!status) return new Response("ignorado", { status: 200 });

  const { error } = await db.from("assinaturas").upsert({
    email,
    status,
    produto: d.product?.name ?? null,
    transacao: d.purchase?.transaction ?? null,
    valida_ate: null,
    atualizada_em: new Date().toISOString(),
  });
  if (error) return new Response(error.message, { status: 500 });
  return new Response("ok");
});
