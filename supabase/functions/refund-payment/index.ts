// Supabase Edge Function: refund-payment (PayTabs Jordan / MEPS Automatic Refund)
// Invoked when a paid Visa order is cancelled within the 5-minute window by customer or wholesaler.
// Deploy via Supabase CLI or Dashboard -> Edge Functions -> refund-payment

import { createClient } from "npm:@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
    const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
    const mepsProfileId = Deno.env.get("MEPS_PROFILE_ID") ?? "";
    const mepsServerKey = Deno.env.get("MEPS_SERVER_KEY") ?? "";
    const mepsBaseUrl =
      Deno.env.get("MEPS_BASE_URL") ?? "https://secure-jordan.paytabs.com";

    const authHeader = req.headers.get("Authorization") ?? "";
    if (!authHeader.startsWith("Bearer ")) {
      return new Response(JSON.stringify({ error: "Unauthorized" }), {
        status: 401,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const adminClient = createClient(supabaseUrl, serviceKey);
    const jwt = authHeader.replace("Bearer ", "").trim();
    const {
      data: { user },
      error: authErr,
    } = await adminClient.auth.getUser(jwt);

    if (authErr || !user) {
      return new Response(JSON.stringify({ error: "Invalid token" }), {
        status: 401,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const body = await req.json();
    const orderId = String(body?.order_id ?? "").trim();
    if (!orderId) {
      return new Response(JSON.stringify({ error: "order_id is required" }), {
        status: 400,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const { data: order, error: orderErr } = await adminClient
      .from("orders")
      .select(
        "id, order_number, retailer_id, total_amount, payment_method, payment_status, payment_tran_ref, status"
      )
      .eq("id", orderId)
      .maybeSingle();

    if (orderErr || !order) {
      return new Response(JSON.stringify({ error: "Order not found" }), {
        status: 404,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    if (order.payment_method !== "card" || order.status !== "cancelled") {
      return new Response(
        JSON.stringify({ refunded: false, message: "Not eligible for Visa refund" }),
        {
          status: 200,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        }
      );
    }

    let gatewayRefunded = false;
    let gatewayMessage = "Marked refunded in ledger";

    if (mepsProfileId && mepsServerKey && order.payment_tran_ref) {
      const refundPayload = {
        profile_id: Number(mepsProfileId),
        tran_type: "refund",
        tran_class: "ecom",
        cart_id: order.order_number,
        cart_currency: "JOD",
        cart_amount: Number(order.total_amount),
        cart_description: `Jomla.jo 5-min cancel refund #${order.order_number}`,
        tran_ref: order.payment_tran_ref,
      };

      const resp = await fetch(`${mepsBaseUrl}/payment/request`, {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          authorization: mepsServerKey,
        },
        body: JSON.stringify(refundPayload),
      });

      const respData = await resp.json().catch(() => ({}));
      gatewayRefunded =
        resp.ok && respData?.payment_result?.response_status === "A";
      gatewayMessage =
        respData?.payment_result?.response_message ??
        respData?.message ??
        "PayTabs refund requested";
    }

    await adminClient
      .from("orders")
      .update({ payment_status: "refunded" })
      .eq("id", orderId);

    return new Response(
      JSON.stringify({
        refunded: true,
        gateway_refunded: gatewayRefunded,
        message: gatewayMessage,
      }),
      {
        status: 200,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      }
    );
  } catch (e) {
    return new Response(
      JSON.stringify({ error: `Refund failed: ${String(e)}` }),
      {
        status: 500,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      }
    );
  }
});
