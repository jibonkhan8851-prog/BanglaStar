// Bangla Star - secure song preparation worker.
// Required Supabase secrets: SUPABASE_URL, SUPABASE_ANON_KEY, SUPABASE_SERVICE_ROLE_KEY,
// OPENAI_API_KEY, REPLICATE_API_TOKEN.
// Audio files only in this first worker version. Video extraction and true lyric alignment
// require a separate media/alignment worker and are not silently simulated.
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const reply = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json" } });

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return reply({ error: "POST_REQUIRED" }, 405);

  const url = Deno.env.get("SUPABASE_URL")!;
  const anon = Deno.env.get("SUPABASE_ANON_KEY")!;
  const service = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const openaiKey = Deno.env.get("OPENAI_API_KEY");
  const replicateToken = Deno.env.get("REPLICATE_API_TOKEN");
  if (!service || !openaiKey || !replicateToken) {
    return reply({
      error: "SERVER_SECRETS_MISSING",
      message: "Set SUPABASE_SERVICE_ROLE_KEY, OPENAI_API_KEY and REPLICATE_API_TOKEN in Edge Function Secrets.",
      required_secrets: ["SUPABASE_SERVICE_ROLE_KEY", "OPENAI_API_KEY", "REPLICATE_API_TOKEN"],
    }, 503);
  }

  const authHeader = req.headers.get("Authorization") || "";
  if (!authHeader.startsWith("Bearer ")) return reply({ error: "SIGN_IN_REQUIRED" }, 401);
  const userClient = createClient(url, anon, { global: { headers: { Authorization: authHeader } } });
  const { data: authData, error: authError } = await userClient.auth.getUser();
  if (authError || !authData.user) return reply({ error: "INVALID_SESSION" }, 401);

  let body: { job_id?: string };
  try { body = await req.json(); } catch { return reply({ error: "INVALID_JSON" }, 400); }
  if (!body.job_id) return reply({ error: "JOB_ID_REQUIRED" }, 400);

  const admin = createClient(url, service, { auth: { persistSession: false } });
  const { data: job, error: jobError } = await admin
    .from("song_processing_jobs").select("*").eq("id", body.job_id)
    .eq("user_id", authData.user.id).single();
  if (jobError || !job) return reply({ error: "JOB_NOT_FOUND" }, 404);
  if (job.source_type !== "audio" || !job.source_path) {
    return reply({ error: "AUDIO_ONLY_FIRST_VERSION", message: "Please use an uploaded audio file. Video and YouTube link processing are not enabled yet." }, 422);
  }
  if (job.status === "processing") return reply({ error: "ALREADY_PROCESSING" }, 409);

  const { data: signed, error: signError } = await admin.storage
    .from("song-processing").createSignedUrl(job.source_path, 3600);
  if (signError || !signed?.signedUrl) return reply({ error: "SOURCE_FILE_UNAVAILABLE" }, 422);

  await admin.from("song_processing_jobs").update({
    status: "processing", error_message: null, updated_at: new Date().toISOString(),
  }).eq("id", job.id);

  try {
    const sourceResponse = await fetch(signed.signedUrl);
    if (!sourceResponse.ok) throw new Error("Could not read uploaded audio.");
    const sourceBlob = await sourceResponse.blob();
    if (sourceBlob.size > 25 * 1024 * 1024) throw new Error("Audio is over the 25 MB transcription limit. Please upload a smaller/compressed audio file.");

    const form = new FormData();
    form.append("file", sourceBlob, "source-audio");
    form.append("model", "gpt-transcribe");
    const transcriptResponse = await fetch("https://api.openai.com/v1/audio/transcriptions", {
      method: "POST",
      headers: { Authorization: `Bearer ${openaiKey}` },
      body: form,
    });
    const transcriptJson = await transcriptResponse.json();
    if (!transcriptResponse.ok) throw new Error(transcriptJson?.error?.message || "Transcription failed.");
    const lyrics = String(transcriptJson.text || "").trim();
    if (!lyrics) throw new Error("No lyrics were detected in this audio.");

    // Demucs source separation. The version is pinned to avoid an unreviewed model change.
    const predictionResponse = await fetch("https://api.replicate.com/v1/predictions", {
      method: "POST",
      headers: {
        Authorization: `Bearer ${replicateToken}`,
        "Content-Type": "application/json",
        Prefer: "wait=60",
      },
      body: JSON.stringify({
        version: "25a173108cff36ef9f80f854c162d01df9e6528be175794b81158fa03836d953",
        input: { audio: signed.signedUrl, stem: "vocals", output_format: "mp3" },
      }),
    });
    const prediction = await predictionResponse.json();
    if (!predictionResponse.ok) throw new Error(prediction?.detail || "Vocal separation request failed.");
    if (prediction.status !== "succeeded") {
      await admin.from("song_processing_jobs").update({
        lyrics, status: "failed",
        error_message: "Lyrics transcribed, but instrumental processing did not finish. Please retry.",
        updated_at: new Date().toISOString(),
      }).eq("id", job.id);
      return reply({ status: "partial", lyrics, message: "Lyrics তৈরি হয়েছে; instrumental separation শেষ হয়নি।" }, 202);
    }

    const out = prediction.output || {};
    const instrumentalUrl = out.other || out.no_vocals || out.instrumental || out.accompaniment;
    if (!instrumentalUrl) throw new Error("Separation completed but no instrumental output was returned.");

    const instrumentalResponse = await fetch(instrumentalUrl);
    if (!instrumentalResponse.ok) throw new Error("Could not download instrumental output.");
    const instrumentalBlob = await instrumentalResponse.blob();
    const safeTitle = String(job.song_title).normalize("NFKD").replace(/[^a-zA-Z0-9\\u0980-\\u09FF]+/g, "-").replace(/^-|-$/g, "").slice(0, 80) || "bangla-star-song";
    const outputPath = `${authData.user.id}/${job.id}/${safeTitle}-instrumental.mp3`;
    const { error: uploadError } = await admin.storage.from("song-processing")
      .upload(outputPath, instrumentalBlob, { contentType: "audio/mpeg", upsert: true });
    if (uploadError) throw new Error("Could not save instrumental audio: " + uploadError.message);

    // This first pass stores the transcript as text. Line-level timestamps are not fabricated.
    const { error: updateError } = await admin.from("song_processing_jobs").update({
      status: "completed", lyrics, timed_lyrics: [], instrumental_path: outputPath,
      error_message: null, updated_at: new Date().toISOString(),
    }).eq("id", job.id);
    if (updateError) throw new Error(updateError.message);

    return reply({ status: "completed", job_id: job.id, lyrics, instrumental_path: outputPath, timed_lyrics: [] });
  } catch (error) {
    const message = error instanceof Error ? error.message : "Song preparation failed.";
    await admin.from("song_processing_jobs").update({
      status: "failed", error_message: message, updated_at: new Date().toISOString(),
    }).eq("id", job.id);
    return reply({ error: "PROCESSING_FAILED", message }, 500);
  }
});
