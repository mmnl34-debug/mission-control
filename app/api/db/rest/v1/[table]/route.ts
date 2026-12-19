// Same-origin proxy for the browser. Access control is Vercel Deployment Protection
// (enabled for all deployments); do not disable that while this route exists.
import { NextRequest, NextResponse } from 'next/server'
import { SB_URL, SB_KEY } from '@/lib/db'

export const dynamic = 'force-dynamic'

const TABLES = new Set([
  'agenda_categories', 'agent_logs', 'agent_sessions', 'alert_rules', 'cost_tracking',
  'goals', 'notes', 'planner_events', 'projects', 'tasks',
])

const FORWARD_REQUEST = ['accept', 'content-type', 'prefer', 'range', 'range-unit', 'accept-profile', 'content-profile']
const FORWARD_RESPONSE = ['content-type', 'content-range', 'preference-applied']

async function handle(req: NextRequest, ctx: { params: Promise<{ table: string }> }) {
  const { table } = await ctx.params
  if (!TABLES.has(table)) return NextResponse.json({ message: 'Unknown table' }, { status: 404 })

  // Block cross-site browser requests that would ride on the login cookie.
  if (req.headers.get('sec-fetch-site') !== 'same-origin') {
    return NextResponse.json({ message: 'Forbidden' }, { status: 403 })
  }

  const query = req.nextUrl.search
  // Never allow an unfiltered bulk update or delete.
  if ((req.method === 'PATCH' || req.method === 'DELETE') && !/[?&](?!select=|order=|limit=)[^=&]+=/.test(query)) {
    return NextResponse.json({ message: 'Filter required' }, { status: 400 })
  }

  const headers = new Headers({ apikey: SB_KEY, Authorization: `Bearer ${SB_KEY}` })
  for (const name of FORWARD_REQUEST) {
    const value = req.headers.get(name)
    if (value) headers.set(name, value)
  }

  const res = await fetch(`${SB_URL}/rest/v1/${table}${query}`, {
    method: req.method,
    headers,
    body: req.method === 'GET' || req.method === 'HEAD' ? undefined : await req.text(),
    cache: 'no-store',
  })

  const out = new Headers({ 'cache-control': 'no-store' })
  for (const name of FORWARD_RESPONSE) {
    const value = res.headers.get(name)
    if (value) out.set(name, value)
  }
  const empty = req.method === 'HEAD' || res.status === 204 || res.status === 205 || res.status === 304
  return new NextResponse(empty ? null : await res.arrayBuffer(), { status: res.status, headers: out })
}

export { handle as GET, handle as HEAD, handle as POST, handle as PATCH, handle as DELETE }
