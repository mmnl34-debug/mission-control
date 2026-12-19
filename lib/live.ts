// Polling replacement for Supabase Realtime. Realtime needs a database key in the
// browser, so changes are detected by polling through the /api/db proxy instead.
import type { SupabaseClient } from '@supabase/supabase-js'

type Row = { id: string } & Record<string, unknown>
export type ChangePayload = {
  eventType: 'INSERT' | 'UPDATE' | 'DELETE'
  new: unknown
  old: unknown
}
type Listener = { event: string; table: string; callback: (payload: ChangePayload) => void }

const INTERVAL_MS = 10_000
const WINDOW = 500
const ORDER_COLUMN: Record<string, string> = {
  agent_sessions: 'last_seen_at',
  cost_tracking: 'recorded_at',
  tasks: 'updated_at',
  notes: 'updated_at',
  planner_events: 'updated_at',
  alert_rules: 'updated_at',
  projects: 'updated_at',
  agent_logs: 'created_at',
}

export function createChannel(client: SupabaseClient) {
  const listeners: Listener[] = []
  const seen = new Map<string, Map<string, string>>()
  let timer: ReturnType<typeof setTimeout> | null = null
  let stopped = false

  async function pollTable(table: string) {
    const column = ORDER_COLUMN[table] ?? 'created_at'
    const { data, error } = await client
      .from(table).select('*').order(column, { ascending: false }).limit(WINDOW)
    if (error || !data || stopped) return

    const previous = seen.get(table)
    const current = new Map((data as Row[]).map(row => [row.id, JSON.stringify(row)]))
    seen.set(table, current)
    if (!previous) return // first poll is the baseline

    const emit = (payload: ChangePayload) => {
      for (const l of listeners) {
        if (l.table === table && (l.event === '*' || l.event === payload.eventType)) l.callback(payload)
      }
    }
    // Oldest first, so listeners that prepend end up newest first.
    for (const row of [...(data as Row[])].reverse()) {
      const before = previous.get(row.id)
      if (before === undefined) emit({ eventType: 'INSERT', new: row, old: {} })
      else if (before !== current.get(row.id)) emit({ eventType: 'UPDATE', new: row, old: { id: row.id } })
    }
    // A missing row only means "deleted" when the whole table fits in the window.
    if (data.length < WINDOW) {
      for (const id of previous.keys()) {
        if (!current.has(id)) emit({ eventType: 'DELETE', new: {}, old: { id } })
      }
    }
  }

  async function tick() {
    if (!document.hidden) {
      const tables = [...new Set(listeners.map(l => l.table))]
      await Promise.all(tables.map(t => pollTable(t).catch(() => {})))
    }
    if (!stopped) timer = setTimeout(tick, INTERVAL_MS)
  }

  const channel = {
    on(_type: 'postgres_changes', filter: { event: string; schema: string; table: string }, callback: Listener['callback']) {
      listeners.push({ event: filter.event, table: filter.table, callback })
      return channel
    },
    subscribe() {
      if (typeof window !== 'undefined') void tick()
      return channel
    },
    unsubscribe() {
      stopped = true
      if (timer) clearTimeout(timer)
    },
  }
  return channel
}
