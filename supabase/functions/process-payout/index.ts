import { createClient } from "npm:@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type, x-supabase-client-platform",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

/**
 * Automated Wholesaler Balance Verification & Bank Payout Disbursement API.
 *
 * Security & Accounting Flow:
 * 1. Authenticates caller JWT via `userClient.auth.getUser()`.
 * 2. Calls server-side Postgres RPC `request_wholesaler_payout` which computes
 *    the exact authoritative balance directly from verified `paid` electronic
 *    orders (confirmed via PayTabs HMAC webhook) minus COD 5% commissions,
 *    minus prior withdrawals, plus verified commission settlements.
 * 3. If a Jordanian Corporate Bank / Disbursement API is configured via Secrets
 *    (`BANK_PAYOUT_API_URL` + `BANK_PAYOUT_API_KEY` — e.g. Bank al Etihad Open
 *    Banking, JoPACC CliQ Corporate Bulk API, Arab Bank H2H, HyperPay/Tap Payouts),
 *    automatically dispatches an idempotent bank transfer (`Idempotency-Key`)
 *    and marks the payout `paid` / `processing` with the returned bank reference.
 * 4. If Corporate Bank API keys are not yet configured, keeps the verified
 *    request safely queued (`pending`) for Admin bank execution.
 */
Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  if (req.method !== "POST") {
    return jsonResponse({ error: "Method not allowed" }, 405);
  }

  try {
    const supabaseUrl = Deno.env.get("SUPABASE_URL")?.trim();
    const supabaseAnonKey = Deno.env.get("SUPABASE_ANON_KEY")?.trim();
    const supabaseServiceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")?.trim();

    if (!supabaseUrl || !supabaseAnonKey || !supabaseServiceRoleKey) {
      return jsonResponse({ error: "Missing Supabase runtime environment." }, 500);
    }

    // 1. Authenticate caller
    const authHeader = req.headers.get("Authorization");
    if (!authHeader || !authHeader.startsWith("Bearer ")) {
      return jsonResponse({ error: "Missing authorization token." }, 401);
    }

    const userClient = createClient(supabaseUrl, supabaseAnonKey, {
      global: { headers: { Authorization: authHeader } },
    });
    const {
      data: { user },
      error: authErr,
    } = await userClient.auth.getUser();

    if (authErr || !user) {
      return jsonResponse({ error: "Unauthorized user." }, 401);
    }

    // 2. Parse payout input
    const body = await req.json();
    const amount = Number(Number(body?.amount ?? 0).toFixed(3));
    const bankName = typeof body?.bank_name === "string" ? body.bank_name.trim() : "";
    const accountHolder =
      typeof body?.account_holder === "string" ? body.account_holder.trim() : "";
    const iban = typeof body?.iban === "string" ? body.iban.trim().toUpperCase() : "";
    const cliqAlias =
      typeof body?.cliq_alias === "string" && body.cliq_alias.trim().length > 0
        ? body.cliq_alias.trim()
        : null;

    if (!Number.isFinite(amount) || amount <= 0) {
      return jsonResponse({ error: "Invalid payout amount." }, 400);
    }
    if (bankName.length < 2 || iban.length < 8) {
      return jsonResponse({ error: "Valid bank_name and iban are required." }, 400);
    }

    // 3. Authoritative server-side balance verification & atomic payout creation
    const { data: payoutRequestId, error: rpcErr } = await userClient.rpc(
      "request_wholesaler_payout",
      {
        p_amount: amount,
        p_bank_name: bankName,
        p_account_holder: accountHolder,
        p_iban: iban,
        p_cliq_alias: cliqAlias,
      },
    );

    if (rpcErr || !payoutRequestId) {
      return jsonResponse(
        { error: rpcErr?.message ?? "Insufficient verified balance." },
        400,
      );
    }

    // 4. Optional Automated Corporate Bank API Disbursement
    const bankApiUrl = Deno.env.get("BANK_PAYOUT_API_URL")?.trim();
    const bankApiKey = Deno.env.get("BANK_PAYOUT_API_KEY")?.trim();
    const companyIban = Deno.env.get("COMPANY_BANK_IBAN")?.trim() ?? "";

    if (bankApiUrl && bankApiKey && bankApiUrl.startsWith("https://")) {
      const adminClient = createClient(supabaseUrl, supabaseServiceRoleKey);

      const bankRes = await fetch(bankApiUrl, {
        method: "POST",
        headers: {
          Authorization: `Bearer ${bankApiKey}`,
          "Content-Type": "application/json",
          "Idempotency-Key": String(payoutRequestId),
        },
        body: JSON.stringify({
          reference_id: String(payoutRequestId),
          source_iban: companyIban,
          beneficiary_name: accountHolder,
          beneficiary_iban: iban,
          beneficiary_bank: bankName,
          beneficiary_cliq_alias: cliqAlias,
          amount_jod: amount,
          currency: "JOD",
          purpose: `Jomla.jo Wholesaler Settlement ${String(payoutRequestId).slice(0, 8)}`,
        }),
      });

      const bankRaw = await bankRes.text();
      let bankData: Record<string, unknown> = {};
      try {
        bankData = JSON.parse(bankRaw);
      } catch {
        bankData = {};
      }

      if (bankRes.ok) {
        const bankRef =
          String(
            bankData.transaction_id ??
              bankData.reference ??
              bankData.transfer_id ??
              `AUTO-${String(payoutRequestId).slice(0, 8).toUpperCase()}`,
          );
        const completedNow = bankData.status === "completed" || bankData.status === "paid";

        await adminClient
          .from("payout_requests")
          .update({
            status: completedNow ? "paid" : "processing",
            bank_reference: bankRef,
            admin_notes: "Automated Corporate Bank API Transfer",
            processed_at: completedNow ? new Date().toISOString() : null,
          })
          .eq("id", payoutRequestId);

        return jsonResponse(
          {
            payout_request_id: payoutRequestId,
            mode: "automated_bank_api",
            status: completedNow ? "paid" : "processing",
            bank_reference: bankRef,
          },
          200,
        );
      } else {
        console.error("Corporate Bank API failed:", bankRes.status);
        // Keep the verified payout in 'pending' so funds are never lost and admin can retry
        await adminClient
          .from("payout_requests")
          .update({
            admin_notes: `Auto bank API returned HTTP ${bankRes.status} — queued for manual transfer.`,
          })
          .eq("id", payoutRequestId);
      }
    }

    return jsonResponse(
      {
        payout_request_id: payoutRequestId,
        mode: "verified_manual_queue",
        status: "pending",
      },
      200,
    );
  } catch (err) {
    console.error("process-payout unexpected error:", err);
    return jsonResponse({ error: "Internal server error." }, 500);
  }
});

function jsonResponse(body: Record<string, unknown>, status: number): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}
