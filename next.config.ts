import type { NextConfig } from "next";

const isDev = process.env.NODE_ENV === "development";

// The browser talks to Supabase directly (sign-in, sign-up, password forms),
// so the CSP must allow that origin. It comes from the env, not a constant.
const supabaseOrigin = process.env.NEXT_PUBLIC_SUPABASE_URL
  ? new URL(process.env.NEXT_PUBLIC_SUPABASE_URL).origin
  : "";

// Content Security Policy without nonces (the "Without Nonces" option in the
// Next.js CSP guide). Nonces need dynamic rendering on every page, which does
// not work with cacheComponents (Partial Prerendering). Inline scripts are
// still needed: the RSC payload and the next-themes script are inline.
// The policy still blocks scripts from other origins, plugins (<object>),
// <base> changes, form posts and fetch calls to other origins, and framing.
// Development also needs 'unsafe-eval' (React debug tools).
const csp = [
  "default-src 'self'",
  `script-src 'self' 'unsafe-inline'${isDev ? " 'unsafe-eval'" : ""}`,
  "style-src 'self' 'unsafe-inline'",
  "img-src 'self' blob: data:",
  "font-src 'self'",
  `connect-src 'self' ${supabaseOrigin}`.trim(),
  "object-src 'none'",
  "base-uri 'self'",
  "form-action 'self'",
  "frame-ancestors 'none'",
  // Not in development: the dev server runs on plain http://localhost.
  ...(isDev ? [] : ["upgrade-insecure-requests"]),
].join("; ");

const nextConfig: NextConfig = {
  cacheComponents: true,
  async headers() {
    return [
      {
        source: "/(.*)",
        headers: [
          { key: "Content-Security-Policy", value: csp },
          // For old browsers that do not know frame-ancestors.
          { key: "X-Frame-Options", value: "DENY" },
        ],
      },
    ];
  },
  async redirects() {
    return [
      // The notes app moved from /notes to /workspace. Old links and bookmarks
      // keep working; the query (?id=5&tags=1,3) is passed through.
      { source: "/notes", destination: "/workspace", permanent: false },
    ];
  },
};

export default nextConfig;
