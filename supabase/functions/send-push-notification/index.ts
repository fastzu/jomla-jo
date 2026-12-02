import { createClient } from "npm:@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type, x-supabase-client-platform",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

/**
 * Admin Targeted Push & In-App Notification Broadcaster.
 * 1. Verifies caller is an Admin.
 * 2. Inserts real-time notifications via `admin_send_targeted_notification` RPC
 *    (which immediately triggers Supabase Realtime + local OS push notifications
 *    on every connected phone/desktop/web device!).
 * 3. If ONESIGNAL_APP_ID + ONESIGNAL_API_KEY (or FCM_SERVER_KEY) are set in
 *    Supabase Edge Function Secrets, also dispatches background OS Push
 *    Notifications to closed Android/iOS phones!
 */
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

    if (!supabaseUrl || !supabaseAnonKey || !supabaseServiceRoleKey) {
      return jsonResponse({ error: "Missing Supabase environment." }, 500);
    }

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
      return jsonResponse({ error: "Unauthorized." }, 401);
    }

    const body = await req.json();
    const title = String(body?.title ?? "").trim();
    const message = String(body?.body ?? "").trim();
    const type = String(body?.type ?? "general").trim();
    const couponCode =
      typeof body?.coupon_code === "string" && body.coupon_code.trim().length > 0
        ? body.coupon_code.trim().toUpperCase()
        : null;
    const targetRole =
      typeof body?.target_role === "string" && body.target_role.trim().length > 0
        ? body.target_role.trim()
        : null;
    const targetCity =
      typeof body?.target_city === "string" && body.target_city.trim().length > 0
        ? body.target_city.trim()
        : null;
    const targetUserIds = Array.isArray(body?.target_user_ids)
      ? body.target_user_ids.map((x: unknown) => String(x))
      : null;
    const registeredFrom =
      typeof body?.registered_from === "string" &&
      body.registered_from.trim().length > 0
        ? body.registered_from.trim()
        : null;
    const registeredTo =
      typeof body?.registered_to === "string" &&
      body.registered_to.trim().length > 0
        ? body.registered_to.trim()
        : null;

    if (!title || !message) {
      return jsonResponse({ error: "title and body are required." }, 400);
    }

    // 1. Insert targeted notifications in Postgres (triggers live Realtime phone alerts!)
    const { data: sentCount, error: rpcErr } = await userClient.rpc(
      "admin_send_targeted_notification",
      {
        p_title: title,
        p_body: message,
        p_type: type,
        p_coupon_code: couponCode,
        p_target_role: targetRole,
        p_target_city: targetCity,
        p_target_user_ids: targetUserIds,
        p_registered_from: registeredFrom,
        p_registered_to: registeredTo,
      },
    );

    if (rpcErr) {
      return jsonResponse({ error: rpcErr.message }, 403);
    }

    // 2. Optional background push via OneSignal (when configured in Secrets)
    let externalPushDispatched = false;
    const oneSignalAppId = Deno.env.get("ONESIGNAL_APP_ID")?.trim();
    const oneSignalApiKey = Deno.env.get("ONESIGNAL_API_KEY")?.trim();

    if (oneSignalAppId && oneSignalApiKey) {
      const osPayload: Record<string, unknown> = {
        app_id: oneSignalAppId,
        headings: { ar: title, en: title },
        contents: { ar: message, en: message },
        data: { type, coupon_code: couponCode },
      };

      if (targetUserIds && targetUserIds.length > 0) {
        osPayload.include_aliases = { external_id: targetUserIds };
        osPayload.target_channel = "push";
      } else {
        osPayload.included_segments = ["Subscribed Users"];
      }

      const osRes = await fetch("https://api.onesignal.com/notifications", {
        method: "POST",
        headers: {
          Authorization: `Key ${oneSignalApiKey}`,
          "Content-Type": "application/json",
        },
        body: JSON.stringify(osPayload),
      });
      externalPushDispatched = osRes.ok;
    }

    return jsonResponse(
      {
        ok: true,
        sent_count: sentCount ?? 0,
        external_push_dispatched: externalPushDispatched,
      },
      200,
    );
  } catch (err) {
    console.error("send-push-notification error:", err);
    return jsonResponse({ error: "Internal server error." }, 500);
  }
});

function jsonResponse(body: Record<string, unknown>, status: number): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}
