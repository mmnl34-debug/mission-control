import { createClient } from '@supabase/supabase-js'
import { SB_URL, SB_KEY } from '@/lib/db'
import { createChannel } from '@/lib/live'

const client = createClient(SB_URL, SB_KEY)

// Only what the browser components use. Live updates are polled, see lib/live.ts.
export const supabase = {
  from: client.from.bind(client),
  channel: (name: string) => {
    void name
    return createChannel(client)
  },
  removeChannel: (channel: ReturnType<typeof createChannel>) => channel.unsubscribe(),
}

export type AgentSession = {
  id: string
  session_id: string
  agent_name: string
  status: 'active' | 'idle' | 'completed' | 'error'
  project: string | null
  current_task: string | null
  model: string
  started_at: string
  last_seen_at: string
  ended_at: string | null
  metadata: Record<string, unknown>
}

export type AgentLog = {
  id: string
  session_id: string | null
  agent_name: string
  event_type: 'task_start' | 'task_complete' | 'tool_use' | 'message' | 'error' | 'info'
  message: string
  details: Record<string, unknown>
  created_at: string
}

export type CostRecord = {
  id: string
  session_id: string | null
  agent_name: string | null
  model: string
  input_tokens: number
  output_tokens: number
  cache_read_tokens: number
  cache_write_tokens: number
  cost_usd: number
  recorded_at: string
  date: string
}

export type Project = {
  id: string
  name: string
  description: string | null
  status: 'active' | 'paused' | 'completed' | 'archived'
  linear_project_id: string | null
  color: string
  created_at: string
  updated_at: string
}

export type Task = {
  id: string
  title: string
  description: string | null
  status: 'todo' | 'in_progress' | 'done'
  project: string | null
  priority: number
  created_at: string
  updated_at: string
}

export type Note = {
  id: string
  title: string | null
  content: string
  project: string | null
  processed: boolean
  processed_at: string | null
  created_at: string
  updated_at: string
}

export type AlertRuleType = 'daily_cost' | 'hourly_spike' | 'agent_idle'

export type AlertRule = {
  id: string
  name: string
  type: AlertRuleType
  threshold: number
  channel: string
  enabled: boolean
  cooldown_minutes: number
  last_fired_at: string | null
  last_message: string | null
  created_at: string
  updated_at: string
}

export type PlannerEvent = {
  id: string
  title: string
  description: string | null
  event_date: string
  event_time: string | null
  project: string | null
  status: 'planned' | 'done' | 'cancelled'
  source: string | null
  category: string | null
  created_at: string
  updated_at: string
}

export type AgendaCategory = {
  id: string
  name: string
  color: string
  is_default: boolean
  created_at: string
}

export type Goal = {
  id: string
  title: string
  description: string | null
  project: string | null
  status: 'active' | 'completed' | 'paused'
  progress: number
  target_date: string | null
  created_at: string
  updated_at: string
}
