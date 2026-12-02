import { createClient } from "npm:@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "content-type, signature",
  "Access-Control-Allow-Methods": "POST, GET, OPTIONS",
};

/**
 * PayTabs Jordan (MEPS) Unified Server-to-Server Webhook Handler
 * Handles:
 * - Wholesale Orders (`ORD-...`)
 * - Wholesaler Commission Settlements (`COMM-<uuid>`)
 * - User Subscriptions (`SUB-<uuid>`)
 * Verifies HMAC-SHA256 `signature` header in constant time + exact JOD amount.
 */
Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  const url = new URL(req.url);
  if (req.method === "GET" && url.searchParams.get("mode") === "return") {
    return new Response(
      `<!DOCTYPE html><html lang="ar" dir="rtl"><head><meta charset="UTF-8"><title>جُملة — Jomla.jo</title></head><body style="font-family:Tahoma,sans-serif;text-align:center;padding:48px"><h2>شكراً لك! تم استلام عملية الدفع</h2><p>يمكنك الآن العودة إلى تطبيق جُملة (Jomla.jo) لمتابعة حالة العملية.</p></body></html>`,
      { status: 200, headers: { "Content-Type": "text/html; charset=utf-8" } },
    );
  }

  if (req.method !== "POST") {
    return jsonResponse({ error: "Method not allowed" }, 405);
  }

  try {
    const supabaseUrl = Deno.env.get("SUPABASE_URL")?.trim() ?? "";
    const supabaseServiceRoleKey =
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")?.trim() ?? "";
    const mepsServerKey = (
      Deno.env.get("MEPS_SERVER_KEY") ?? Deno.env.get("MEPS_API_KEY") ?? ""
    ).trim();

    if (!supabaseUrl || !supabaseServiceRoleKey || !mepsServerKey) {
      return jsonResponse({ error: "Webhook misconfigured" }, 500);
    }

    const rawBody = await req.text();
    const incomingSignature =
      req.headers.get("signature") ?? req.headers.get("Signature") ?? "";

    const adminClient = createClient(supabaseUrl, supabaseServiceRoleKey);

    if (!incomingSignature) {
      await logWebhook(adminClient, {
        verified: false,
        response_status: "MISSING_SIGNATURE",
      });
      return jsonResponse({ error: "Missing signature header" }, 403);
    }

    const expectedSignature = await hmacSha256Hex(rawBody, mepsServerKey);
    const isValid = timingSafeEqualHex(
      expectedSignature.toLowerCase(),
      incomingSignature.trim().toLowerCase(),
    );

    if (!isValid) {
      await logWebhook(adminClient, {
        verified: false,
        response_status: "INVALID_SIGNATURE",
      });
      return jsonResponse({ error: "Invalid webhook signature" }, 403);
    }

    const payload = JSON.parse(rawBody);
    const cartId = String(payload?.cart_id ?? "").trim();
    const tranRef = String(payload?.tran_ref ?? "").trim();
    const currency = String(payload?.cart_currency ?? "").toUpperCase();
    const paidAmount = Number(Number(payload?.cart_amount ?? 0).toFixed(3));
    const responseStatus = String(
      payload?.payment_result?.response_status ?? "",
    ).toUpperCase();

    await logWebhook(adminClient, {
      order_number: cartId,
      tran_ref: tranRef,
      response_status: responseStatus,
      amount: paidAmount,
      currency,
      verified: true,
    });

    if (!cartId) {
      return jsonResponse({ error: "Missing cart_id" }, 400);
    }

    const isDeclined = ["D", "E", "V", "X"].includes(responseStatus);

    // 1) Commission Payment (`COMM-<uuid>`)
    if (cartId.startsWith("COMM-")) {
      const commId = cartId.slice(5);
      const { data: comm, error: commErr } = await adminClient
        .from("commission_payments")
        .select("id, amount, status")
        .eq("id", commId)
        .single();

      if (commErr || !comm) {
        return jsonResponse({ error: "Commission payment not found" }, 404);
      }
      if (comm.status === "paid") {
        return jsonResponse({ ok: true, idempotent: true }, 200);
      }

      const expected = Number(Number(comm.amount).toFixed(3));
      if (
        responseStatus === "A" &&
        currency === "JOD" &&
        Math.abs(paidAmount - expected) < 0.001
      ) {
        await adminClient
          .from("commission_payments")
          .update({
            status: "paid",
            admin_notes: `PayTabs MEPS Ref: ${tranRef}`,
            verified_at: new Date().toISOString(),
          })
          .eq("id", comm.id);
        return jsonResponse({ ok: true, status: "paid" }, 200);
      }
      if (isDeclined) {
        await adminClient
          .from("commission_payments")
          .update({ status: "rejected", admin_notes: `MEPS Declined: ${responseStatus}` })
          .eq("id", comm.id);
      }
      return jsonResponse({ ok: true, status: responseStatus }, 200);
    }

    // 2) Subscription Payment (`SUB-<uuid>`)
    if (cartId.startsWith("SUB-")) {
      const subId = cartId.slice(4);
      const { data: sub, error: subErr } = await adminClient
        .from("user_subscriptions")
        .select("id, user_id, plan_code, billing_cycle, amount, payment_status")
        .eq("id", subId)
        .single();

      if (subErr || !sub) {
        return jsonResponse({ error: "Subscription not found" }, 404);
      }
      if (sub.payment_status === "paid") {
        return jsonResponse({ ok: true, idempotent: true }, 200);
      }

      const expected = Number(Number(sub.amount).toFixed(3));
      if (
        responseStatus === "A" &&
        currency === "JOD" &&
        Math.abs(paidAmount - expected) < 0.001
      ) {
        const now = new Date();
        const expires = new Date(now.getTime());
        if (sub.billing_cycle === "yearly") {
          expires.setFullYear(expires.getFullYear() + 1);
        } else {
          expires.setMonth(expires.getMonth() + 1);
        }

        await adminClient
          .from("user_subscriptions")
          .update({
            payment_status: "paid",
            status: "active",
            payment_tran_ref: tranRef || null,
            starts_at: now.toISOString(),
            expires_at: expires.toISOString(),
          })
          .eq("id", sub.id);

        await adminClient
          .from("profiles")
          .update({
            subscription_plan: sub.plan_code,
            subscription_expires_at: expires.toISOString(),
          })
          .eq("id", sub.user_id);

        return jsonResponse({ ok: true, status: "active" }, 200);
      }
      if (isDeclined) {
        await adminClient
          .from("user_subscriptions")
          .update({ payment_status: "failed", status: "cancelled" })
          .eq("id", sub.id);
      }
      return jsonResponse({ ok: true, status: responseStatus }, 200);
    }

    // 3) Wholesale Order (`ORD-...`)
    const { data: order, error: orderErr } = await adminClient
      .from("orders")
      .select("id, order_number, total_amount, payment_status")
      .eq("order_number", cartId)
      .single();

    if (orderErr || !order) {
      return jsonResponse({ error: "Order not found" }, 404);
    }
    if (order.payment_status === "paid") {
      return jsonResponse({ ok: true, idempotent: true }, 200);
    }

    const expectedAmount = Number(Number(order.total_amount).toFixed(3));
    const amountMatches = Math.abs(paidAmount - expectedAmount) < 0.001;

    if (responseStatus === "A" && currency === "JOD" && amountMatches) {
      await adminClient
        .from("orders")
        .update({
          payment_status: "paid",
          status: "processing",
          payment_tran_ref: tranRef || null,
          paid_at: new Date().toISOString(),
        })
        .eq("id", order.id);
      return jsonResponse({ ok: true, status: "paid" }, 200);
    }

    if (responseStatus === "A" && (!amountMatches || currency !== "JOD")) {
      return jsonResponse({ error: "Amount or currency mismatch" }, 400);
    }

    if (isDeclined) {
      await adminClient
        .from("orders")
        .update({
          payment_status: "failed",
          payment_tran_ref: tranRef || null,
        })
        .eq("id", order.id);
    }

    return jsonResponse({ ok: true, status: responseStatus }, 200);
  } catch (err) {
    console.error("payment-webhook error:", err);
    return jsonResponse({ error: "Webhook processing error" }, 500);
  }
});

async function hmacSha256Hex(message: string, secret: string): Promise<string> {
  const enc = new TextEncoder();
  const key = await crypto.subtle.importKey(
    "raw",
    enc.encode(secret),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const sigBuffer = await crypto.subtle.sign("HMAC", key, enc.encode(message));
  return Array.from(new Uint8Array(sigBuffer))
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
}

function timingSafeEqualHex(a: string, b: string): boolean {
  if (a.length !== b.length || a.length === 0) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) {
    diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  }
  return diff === 0;
}

async function logWebhook(
  adminClient: ReturnType<typeof createClient>,
  entry: Record<string, unknown>,
): Promise<void> {
  try {
    await adminClient.from("payment_webhook_logs").insert(entry);
  } catch (e) {
    console.error("Failed to insert webhook log:", e);
  }
}

function jsonResponse(body: Record<string, unknown>, status: number): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}
