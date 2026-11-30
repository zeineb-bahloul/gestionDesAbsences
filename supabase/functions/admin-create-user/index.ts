import { createClient } from "jsr:@supabase/supabase-js@2";

interface CreateUserBody {
  email?: string;
  password?: string;
  full_name?: string;
  role?: string;
  student_number?: string;
  employee_number?: string;
  group_id?: string;
  academic_year?: string;
}

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  if (req.method !== "POST") {
    return json({ error: "Méthode interdite." }, 405);
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY") ?? "";
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
  if (!supabaseUrl || !anonKey || !serviceKey) {
    return json({ error: "La fonction n'est pas configurée." }, 500);
  }
  const authHeader = req.headers.get("Authorization");
  if (!authHeader) {
    return json({ error: "Non authentifié." }, 401);
  }

  const caller = createClient(supabaseUrl, anonKey, {
    global: { headers: { Authorization: authHeader } },
  });
  const { data: userData, error: userError } = await caller.auth.getUser();
  if (userError || !userData.user) {
    return json({ error: "Non authentifié." }, 401);
  }

  const { data: profile, error: profileError } = await caller
    .from("profiles")
    .select("role, is_active")
    .eq("id", userData.user.id)
    .single();
  if (profileError || profile?.role !== "director" || profile?.is_active !== true) {
    return json({ error: "Seul le directeur peut créer un compte." }, 403);
  }

  let body: CreateUserBody;
  try {
    body = await req.json();
  } catch {
    return json({ error: "Requête invalide." }, 400);
  }

  const email = body.email?.trim().toLowerCase() ?? "";
  const fullName = body.full_name?.trim() ?? "";
  const password = body.password ?? "";
  const role = body.role;
  if (!email.includes("@") || !email.includes(".")) {
    return json({ error: "Saisissez un email valide." }, 400);
  }
  if (fullName.length < 1 || fullName.length > 120) {
    return json({ error: "Le nom doit contenir entre 1 et 120 caractères." }, 400);
  }
  if (password.length < 6) {
    return json({ error: "Le mot de passe doit contenir au moins 6 caractères." }, 400);
  }
  if (role !== "student" && role !== "teacher") {
    return json({ error: "Le rôle doit être étudiant ou enseignant." }, 400);
  }

  const groupId = body.group_id?.trim() ?? "";
  const academicYear = body.academic_year?.trim() ?? "";
  if (role === "student" && groupId !== "" && academicYear.length < 4) {
    return json({ error: "Indiquez l'année scolaire de l'inscription." }, 400);
  }

  const admin = createClient(supabaseUrl, serviceKey);
  if (role === "student" && groupId !== "") {
    const { data: group, error: groupError } = await admin
      .from("groups")
      .select("id")
      .eq("id", groupId)
      .maybeSingle();
    if (groupError || !group) {
      return json({ error: "Le groupe sélectionné n'existe pas." }, 400);
    }
  }

  const appMetadata: Record<string, string> = { role };
  const studentNumber = body.student_number?.trim() ?? "";
  const employeeNumber = body.employee_number?.trim() ?? "";
  if (role === "student" && studentNumber !== "") {
    appMetadata.student_number = studentNumber;
  }
  if (role === "teacher" && employeeNumber !== "") {
    appMetadata.employee_number = employeeNumber;
  }

  const { data: created, error: createError } = await admin.auth.admin.createUser({
    email,
    password,
    email_confirm: true,
    app_metadata: appMetadata,
    user_metadata: { full_name: fullName },
  });
  if (createError || !created.user) {
    const message = createError?.message?.toLowerCase().includes("already")
      ? "Un compte existe déjà avec cet email."
      : "La création du compte a échoué.";
    return json({ error: message }, 400);
  }

  if (role === "student" && groupId !== "") {
    const { error: enrollError } = await admin.from("enrollments").insert({
      student_id: created.user.id,
      group_id: groupId,
      academic_year: academicYear,
      status: "active",
    });
    if (enrollError) {
      return json({
        error: `Le compte est créé, mais l'inscription a échoué : ${enrollError.message}`,
      }, 400);
    }
  }

  return json({ user_id: created.user.id, role }, 200);
});

function json(payload: unknown, status: number): Response {
  return new Response(JSON.stringify(payload), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}
