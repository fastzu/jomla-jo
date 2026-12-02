import { createClient } from "npm:@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type, x-supabase-client-platform",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const DEFAULT_PAYTABS_JORDAN_ENDPOINT =
  "https://secure-jordan.paytabs.com/payment/request";

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  if (req.method !== "POST") {
    return jsonResponse({ error: "Method not allowed" }, 405);
  }

  try {
    const supabaseUrl = Deno.env.get("SUPABASE_URL")?.trim() ?? "";
    const supabaseAnonKey = Deno.env.get("SUPABASE_ANON_KEY")?.trim() ?? "";
    const supabaseServiceRoleKey =
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")?.trim() ?? "";
    const mepsServerKey = (
      Deno.env.get("MEPS_SERVER_KEY") ?? Deno.env.get("MEPS_API_KEY") ?? ""
    ).trim();
    const mepsProfileIdRaw = (
      Deno.env.get("MEPS_PROFILE_ID") ?? Deno.env.get("MEPS_USER_ID") ?? ""
    ).trim();
    const paytabsEndpoint = (
      Deno.env.get("MEPS_ENDPOINT") ?? DEFAULT_PAYTABS_JORDAN_ENDPOINT
    ).trim();

    if (!supabaseUrl || !supabaseAnonKey || !supabaseServiceRoleKey) {
      return jsonResponse({ error: "Missing Supabase runtime environment." }, 500);
    }
    if (!mepsServerKey) {
      return jsonResponse(
        { error: "Missing Edge Function secret: MEPS_SERVER_KEY." },
        500,
      );
    }
    const mepsProfileId = Number(mepsProfileIdRaw);
    if (!mepsProfileIdRaw || !Number.isFinite(mepsProfileId) || mepsProfileId <= 0) {
      return jsonResponse(
        { error: "Missing or non-numeric Edge Function secret: MEPS_PROFILE_ID." },
        500,
      );
    }

    // 1. Authenticate caller JWT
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
      return jsonResponse(
        { error: "Unauthorized user session. Please sign in again." },
        401,
      );
    }

    const body = await req.json();
    const paymentType =
      typeof body?.payment_type === "string"
        ? body.payment_type.trim().toLowerCase()
        : "order";
    const referenceId = (
      typeof body?.reference_id === "string"
        ? body.reference_id
        : typeof body?.order_id === "string"
          ? body.order_id
          : ""
    ).trim();

    const returnUrl =
      typeof body?.return_url === "string" &&
      body.return_url.startsWith("https://")
        ? body.return_url
        : `${supabaseUrl}/functions/v1/payment-webhook?mode=return`;

    if (!referenceId) {
      return jsonResponse({ error: "reference_id or order_id is required." }, 400);
    }

    const adminClient = createClient(supabaseUrl, supabaseServiceRoleKey);

    const { data: profile } = await adminClient
      .from("profiles")
      .select("full_name, phone, business_name, city, address_details")
      .eq("id", user.id)
      .single();

    let cartId = "";
    let cartDescription = "";
    let amountJod = 0;
    let shippingPhone = profile?.phone || "0790000000";
    let shippingAddress = profile?.address_details || "Amman";
    let shippingCity = profile?.city || "Amman";

    if (paymentType === "commission") {
      const { data: comm, error: commErr } = await adminClient
        .from("commission_payments")
        .select("*")
        .eq("id", referenceId)
        .maybeSingle();

      if (commErr) {
        return jsonResponse(
          { error: `DB error (commission_payments): ${commErr.message}` },
          500,
        );
      }
      if (!comm) {
        return jsonResponse({ error: "Commission payment record not found." }, 404);
      }
      if (comm.wholesaler_id !== user.id) {
        return jsonResponse({ error: "Forbidden: not owner." }, 403);
      }
      if (comm.status === "paid") {
        return jsonResponse({ error: "Commission payment already paid." }, 409);
      }

      cartId = `COMM-${comm.id}`;
      cartDescription = `Jomla.jo Commission Settlement ${String(comm.id).slice(0, 8)}`;
      amountJod = Number(Number(comm.amount).toFixed(3));
    } else if (paymentType === "subscription") {
      const { data: sub, error: subErr } = await adminClient
        .from("user_subscriptions")
        .select("*")
        .eq("id", referenceId)
        .maybeSingle();

      if (subErr) {
        return jsonResponse(
          { error: `DB error (user_subscriptions): ${subErr.message}` },
          500,
        );
      }
      if (!sub) {
        return jsonResponse({ error: "Subscription record not found." }, 404);
      }
      if (sub.user_id !== user.id) {
        return jsonResponse({ error: "Forbidden: not owner." }, 403);
      }
      if (sub.payment_status === "paid") {
        return jsonResponse({ error: "Subscription already paid." }, 409);
      }

      cartId = `SUB-${sub.id}`;
      cartDescription = `Jomla.jo Subscription (${sub.plan_code} - ${sub.billing_cycle})`;
      amountJod = Number(Number(sub.amount).toFixed(3));
    } else {
      // Default: Wholesale Order
      const { data: order, error: orderErr } = await adminClient
        .from("orders")
        .select("*")
        .eq("id", referenceId)
        .maybeSingle();

      if (orderErr) {
        return jsonResponse(
          { error: `DB error (orders): ${orderErr.message}` },
          500,
        );
      }
      if (!order) {
        return jsonResponse({ error: "Order not found." }, 404);
      }
      if (order.retailer_id !== user.id) {
        return jsonResponse({ error: "Forbidden: not order owner." }, 403);
      }
      if (order.payment_method !== "card") {
        return jsonResponse({ error: "Order payment method is not card." }, 400);
      }
      if (order.payment_status === "paid") {
        return jsonResponse({ error: "Order is already paid." }, 409);
      }

      cartId = String(order.order_number);
      cartDescription = `Jomla.jo Wholesale Order ${order.order_number}`;
      amountJod = Number(Number(order.total_amount).toFixed(3));
      shippingPhone = order.shipping_phone || shippingPhone;
      shippingAddress = order.shipping_address || shippingAddress;
      shippingCity = order.shipping_city || shippingCity;
    }

    if (!Number.isFinite(amountJod) || amountJod <= 0) {
      return jsonResponse({ error: "Invalid payment amount." }, 400);
    }

    const webhookUrl = `${supabaseUrl}/functions/v1/payment-webhook`;
    const paytabsPayload = {
      profile_id: mepsProfileId,
      tran_type: "sale",
      tran_class: "ecom",
      cart_id: cartId,
      cart_description: cartDescription,
      cart_currency: "JOD",
      cart_amount: amountJod,
      callback: webhookUrl,
      return: returnUrl,
      hide_shipping: true,
      customer_details: {
        name: profile?.full_name || "Jomla Customer",
        email: user.email || "customer@jomla.jo",
        phone: shippingPhone,
        street1: shippingAddress,
        city: shippingCity,
        state: shippingCity,
        country: "JO",
        zip: "11111",
      },
    };

    const ptResponse = await fetch(paytabsEndpoint, {
      method: "POST",
      headers: {
        Authorization: mepsServerKey,
        "Content-Type": "application/json",
        Accept: "application/json",
      },
      body: JSON.stringify(paytabsPayload),
    });

    const rawText = await ptResponse.text();
    let ptData: Record<string, unknown> = {};
    try {
      ptData = JSON.parse(rawText);
    } catch {
      ptData = { message: rawText.slice(0, 180) };
    }

    const redirectUrl =
      typeof ptData.redirect_url === "string" ? ptData.redirect_url : "";
    const tranRef = typeof ptData.tran_ref === "string" ? ptData.tran_ref : null;

    if (!ptResponse.ok || !redirectUrl) {
      const gatewayMsg =
        typeof ptData.message === "string" && ptData.message.trim().length > 0
          ? ptData.message.trim()
          : `HTTP ${ptResponse.status}`;
      console.error("PayTabs MEPS rejected:", ptResponse.status, gatewayMsg);
      return jsonResponse(
        { error: `PayTabs MEPS (${ptResponse.status}): ${gatewayMsg}` },
        502,
      );
    }

    if (paymentType === "order") {
      await adminClient
        .from("orders")
        .update({ payment_status: "pending", payment_tran_ref: tranRef })
        .eq("id", referenceId);
    } else if (paymentType === "subscription") {
      await adminClient
        .from("user_subscriptions")
        .update({ payment_status: "pending", payment_tran_ref: tranRef })
        .eq("id", referenceId);
    }

    return jsonResponse(
      {
        redirect_url: redirectUrl,
        tran_ref: tranRef,
        cart_id: cartId,
      },
      200,
    );
  } catch (err) {
    console.error("create-payment unexpected error:", err);
    return jsonResponse({ error: "Internal server error." }, 500);
  }
});

function jsonResponse(body: Record<string, unknown>, status: number): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}
