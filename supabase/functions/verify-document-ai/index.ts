// Supabase Edge Function: verify-document-ai
// Optional Gemini Vision AI inspection for Jordanian Commercial Registries,
// Vocational Licenses, and Jordanian Bank Cheques (bank name + due date + tamper check).
// Set secret GEMINI_API_KEY in Supabase Dashboard -> Edge Functions -> Secrets to enable AI OCR.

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
    const geminiKey = Deno.env.get("GEMINI_API_KEY") ?? "";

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
    const docType = String(body?.doc_type ?? "commercial_registry");
    const imageBase64 = String(body?.image_base64 ?? "");
    const mimeType = String(body?.mime_type ?? "image/jpeg");
    const expectedBank = String(body?.expected_bank ?? "");
    const expectedDueDate = String(body?.expected_due_date ?? "");

    if (!imageBase64) {
      return new Response(JSON.stringify({ error: "image_base64 required" }), {
        status: 400,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    if (!geminiKey) {
      return new Response(
        JSON.stringify({
          ai_enabled: false,
          message: "GEMINI_API_KEY not configured — using on-device forensics",
        }),
        {
          status: 200,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        }
      );
    }

    const prompt =
      docType === "cheque"
        ? `You are a strict Jordanian banking fraud & cheque verifier. Inspect this Jordanian bank cheque photo.
Expected bank: "${expectedBank}", Expected due date: "${expectedDueDate}".
Return ONLY valid JSON (no markdown) with keys:
{
  "bank_name": string or null,
  "due_date": "YYYY-MM-DD" or null,
  "cheque_number": string or null,
  "amount_jod": number or null,
  "has_micr_line": boolean,
  "has_signature": boolean,
  "tampering_detected": boolean,
  "notes_ar": string
}`
        : `You are a strict Jordanian government document verifier (Ministry of Industry & Trade Commercial Registry السجل التجاري / Greater Amman Municipality Vocational License رخصة المهن).
Inspect this document image and return ONLY valid JSON (no markdown) with keys:
{
  "document_type": "commercial_registry" | "vocational_license" | "unknown",
  "business_name": string or null,
  "license_number": string or null,
  "expiry_date": "YYYY-MM-DD" or null,
  "has_official_stamp": boolean,
  "has_government_qr": boolean,
  "tampering_detected": boolean,
  "notes_ar": string
}`;

    const resp = await fetch(
      `https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=${geminiKey}`,
      {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          contents: [
            {
              parts: [
                { text: prompt },
                { inline_data: { mime_type: mimeType, data: imageBase64 } },
              ],
            },
          ],
          generationConfig: { responseMimeType: "application/json" },
        }),
      }
    );

    if (!resp.ok) {
      return new Response(
        JSON.stringify({ ai_enabled: false, message: "Vision API fallback" }),
        {
          status: 200,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        }
      );
    }

    const data = await resp.json();
    const rawText =
      data?.candidates?.[0]?.content?.parts?.[0]?.text ?? "{}";
    let parsed: Record<string, unknown> = {};
    try {
      parsed = JSON.parse(rawText);
    } catch {
      parsed = {};
    }

    return new Response(
      JSON.stringify({ ai_enabled: true, ...parsed }),
      {
        status: 200,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      }
    );
  } catch (e) {
    return new Response(
      JSON.stringify({ ai_enabled: false, error: String(e) }),
      {
        status: 200,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      }
    );
  }
});
