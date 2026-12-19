// Single place for database access settings.
// Server: talks to Supabase directly, preferably with the secret key.
// Browser: talks to our own /api/db proxy, so no database key is shipped to clients.
const isServer = typeof window === 'undefined'

export const SB_URL: string = isServer
  ? process.env.NEXT_PUBLIC_SUPABASE_URL!
  : `${window.location.origin}/api/db`

export const SB_KEY: string = isServer
  ? process.env.SUPABASE_SECRET_KEY || process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY!
  : 'proxy'
