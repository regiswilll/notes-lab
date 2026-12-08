import { createClient } from "@/lib/supabase/server";
import { type EmailOtpType } from "@supabase/supabase-js";
import { redirect } from "next/navigation";
import { type NextRequest } from "next/server";

// Only same-site paths, so the link can't send users to another website.
// The URL parser reads `next` the same way as a browser does. A check on the
// text alone is not sufficient: browsers read "/\evil.com" as "//evil.com".
function safeNext(next: string | null, origin: string) {
  if (!next) return "/workspace";
  try {
    const url = new URL(next, origin);
    if (url.origin === origin) return url.pathname + url.search + url.hash;
  } catch {
    // Not a valid URL: use the default.
  }
  return "/workspace";
}

// Email links (sign-up confirmation, password reset) land here. Supabase sends
// either a `code` (its default email template, PKCE flow) or a `token_hash`
// (a custom template that links here directly). Both start a session.
export async function GET(request: NextRequest) {
  const { searchParams, origin } = new URL(request.url);
  const code = searchParams.get("code");
  const token_hash = searchParams.get("token_hash");
  const type = searchParams.get("type") as EmailOtpType | null;
  const next = safeNext(searchParams.get("next"), origin);

  if (code || (token_hash && type)) {
    const supabase = await createClient();

    const { error } = code
      ? await supabase.auth.exchangeCodeForSession(code)
      : await supabase.auth.verifyOtp({ type: type!, token_hash: token_hash! });

    if (!error) {
      redirect(next);
    } else {
      redirect(`/auth/error?error=${encodeURIComponent(error.message)}`);
    }
  }

  redirect(`/auth/error?error=${encodeURIComponent("No token hash or type")}`);
}
