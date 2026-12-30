/* oxlint-disable react/only-export-components */
// app/src/api/session.tsx

import { createContext, useCallback, useContext, useEffect, useRef, useState, type ReactNode } from 'react'
import { Navigate } from 'react-router-dom'
import { API_URL, api, getTokens, getStoredMe, onSessionLost, setTokens, setStoredMe, showError, type Tokens } from './client'
import { toast } from '../components/toast'
import Phone from '../components/Phone'
import type { EarningsSummary } from './types'

/** GET /v1/me */
export type Me = {
  id: string; partner_code: string; full_name: string; phone: string; email: string | null
  status: 'onboarding' | 'active' | 'suspended' | 'deactivated'; kyc_status: 'not_started' | 'in_review' | 'verified' | 'rejected'
  is_online: boolean; language: LangCode; date_of_birth: string | null; blood_group: string | null; address: string | null
  rating: number; referral_code: string; vehicle_type: string; delivery_radius_km: number; partner_since: string
  city: { id: number; name: string }; hub: { id: string; name: string } | null; deliveries: number
}

export type LangCode = 'en' | 'ta' | 'hi' | 'ml' | 'te' | 'kn'
export const LANGS: Record<LangCode, string> = { en: 'English', ta: 'Tamil', hi: 'Hindi', ml: 'Malayalam', te: 'Telugu', kn: 'Kannada' }

/** Sign-up / login waiting for its OTP (kept across reloads of the OTP screen). */
export type PendingOtp = { purpose: 'signup' | 'login'; phone: string; devCode?: string; signup?: Record<string, unknown> }

type Session = {
  status: 'loading' | 'in' | 'out'
  me: Me | null
  refreshMe: () => Promise<Me | null>
  signIn: (t: Tokens) => Promise<Me | null>
  signOut: () => Promise<void>
  pending: PendingOtp | null
  setPending: (p: PendingOtp | null) => void
  online: boolean
  setOnline: (v: boolean) => Promise<boolean>
  lang: string
  setLang: (name: string) => Promise<void>
  trial: boolean
}

const Ctx = createContext<Session>(null as unknown as Session)
export const useSession = () => useContext(Ctx)

const PENDING_KEY = 'vpn.pending'
const readPending = (): PendingOtp | null => { try { return JSON.parse(sessionStorage.getItem(PENDING_KEY) ?? 'null') } catch { return null } }

export function SessionProvider({ children }: { children: ReactNode }) {
  const cachedMe = getStoredMe()
  const [status, setStatus] = useState<Session['status']>(
    getTokens() ? (cachedMe ? 'in' : 'loading') : 'out',
  )
  const [me, setMeState] = useState<Me | null>(cachedMe) // Use cached profile for instant app open
  const [pending, setPendingState] = useState<PendingOtp | null>(readPending)
  const [trial, setTrial] = useState(false)

  // Wrapper to update both state and local storage. Accepts direct value or updater function.
  const setMe = useCallback((m: Me | null | ((prev: Me | null) => Me | null)) => {
    setMeState((prev) => {
      const next = typeof m === 'function' ? m(prev) : m
      setStoredMe(next)
      return next
    })
  }, [])

  /** Bumped on every sign-out so a /v1/me request that was already in flight can't sign the partner back in. */
  const epoch = useRef(0)
  useEffect(() => {
    fetch(API_URL + '/health/ready').then((r) => r.json()).then((h) => setTrial(!!h.trial)).catch(() => {})
  }, [])

  const refreshMe = useCallback(async () => {
    const mine = epoch.current
    try {
      const m = await api<Me>('/v1/me')
      if (mine !== epoch.current || !getTokens()) return null // signed out while this was loading
      setMe(m)
      setStatus('in')
      return m
    } catch (e) {
      if (mine !== epoch.current) return null
      if (!getTokens()) setStatus('out')
      else { setStatus('in'); showError(e) }
      return null
    }
  }, [setMe])

  useEffect(() => {
    if (!getTokens()) return
    const t = setTimeout(() => { void refreshMe() }, 0)
    return () => clearTimeout(t)
  }, [refreshMe])

  useEffect(() => {
    return onSessionLost(() => {
      // Invalidate any in-flight /v1/me request before clearing the session.
      epoch.current += 1
      setMe(null)
      setStatus('out')
      toast('Your session ended. Please log in again.')
    })
  }, [setMe])

  const signIn = useCallback(async (t: Tokens) => {
    setTokens(t)
    return refreshMe()
  }, [refreshMe])

  const signOut = useCallback(async () => {
    const t = getTokens()
    // Sign out on this phone first, right away. Revoking the token on the server can take up to a minute when the
    // free server is asleep, and must never keep the partner stuck on a screen they chose to leave.
    epoch.current += 1
    pendingDeliveryCredits.clear()
    rawEarningsBase.clear()
    setTokens(null)
    setMe(null) // This clears state and local storage
    setPendingState(null)
    try { sessionStorage.removeItem(PENDING_KEY) } catch { /* ignore */ }
    setStatus('out')
    if (t) void api('/v1/auth/logout', { body: { refreshToken: t.refreshToken }, auth: false }).catch(() => {})
  }, [setMe])

  const setPending = useCallback((p: PendingOtp | null) => {
    setPendingState(p)
    try {
      if (p) sessionStorage.setItem(PENDING_KEY, JSON.stringify(p))
      else sessionStorage.removeItem(PENDING_KEY)
    } catch { /* ignore */ }
  }, [])

  const setOnline = useCallback(async (v: boolean) => {
    const prev = me
    if (me) setMe({ ...me, is_online: v })
    try {
      await api('/v1/me/online', { method: 'PUT', body: { online: v } })
      return true
    } catch (e) {
      setMe(prev)
      showError(e)
      return false
    }
  }, [me, setMe])

  const setLang = useCallback(async (name: string) => {
    const code = (Object.keys(LANGS) as LangCode[]).find((k) => LANGS[k] === name)
    if (!code) return
    await api('/v1/me', { method: 'PATCH', body: { language: code } })
    setMe((m) => (m ? { ...m, language: code } : m))
  }, [setMe])

  return (
    <Ctx.Provider value={{ status, me, refreshMe, signIn, signOut, pending, setPending,
      online: !!me?.is_online, setOnline, lang: LANGS[me?.language ?? 'en'], setLang, trial }}>
      {children}
    </Ctx.Provider>
  )
}

/** Wraps screens that need a signed-in partner. */
export function RequireAuth({ children }: { children: ReactNode }) {
  const { status } = useSession()
  if (status === 'out') return <Navigate to="/login" replace />
  if (status === 'loading') return <Loading />
  return <>{children}</>
}

export function Loading({ label = 'Loading…' }: { label?: string }) {
  return (
    <Phone>
      <div style={{ position: 'absolute', inset: 0, display: 'flex', flexDirection: 'column', alignItems: 'center', justifyContent: 'center', gap: 14 }}>
        <span className="spin" style={{ width: 34, height: 34, borderRadius: 17, border: '3px solid #dfe5dd', borderTopColor: '#095334' }} />
        <p style={{ font: '600 14px/20px Inter', color: '#5e6b62' }}>{label}</p>
      </div>
    </Phone>
  )
}

/** Load JSON from the API. `path = null` skips loading. `onData` runs before state is updated. */
export function useApi<T>(path: string | null, onData?: (d: T) => void) {
  const [data, setData] = useState<T | null>(null)
  const [error, setError] = useState<unknown>(null)
  const [loading, setLoading] = useState(!!path)
  const seq = useRef(0)
  const load = useCallback(async () => {
    if (!path) return
    const n = ++seq.current
    setLoading(true)
    try {
      const d = await api<T>(path)
      if (n === seq.current) { if (onData) onData(d); setData(d); setError(null) }
    } catch (e) {
      if (n === seq.current) { setError(e); showError(e) }
    } finally {
      if (n === seq.current) setLoading(false)
    }
  }, [path, onData])
  useEffect(() => {
    const t = setTimeout(() => { void load() }, 0)
    return () => clearTimeout(t)
  }, [load])
  return { data, error, loading, reload: load, setData }
}

/** Notify mounted screens whenever a delivery changes the partner's wallet. */
const earningsListeners = new Set<() => void>()
export const onEarningsChanged = (fn: () => void) => {
  earningsListeners.add(fn)
  return () => { earningsListeners.delete(fn) }
}
export const notifyEarningsChanged = () => {
  earningsListeners.forEach((fn) => fn())
}

/** Notify mounted screens when order crate counts change. */
const orderChangeListeners = new Set<() => void>()
export const onOrderChanged = (fn: () => void) => {
  orderChangeListeners.add(fn)
  return () => { orderChangeListeners.delete(fn) }
}
export const notifyOrderChanged = () => {
  orderChangeListeners.forEach((fn) => fn())
}

type PendingCredit = {
  id: string
  deliveredAt: string
  basePaise: number
  distancePaise: number
  tipPaise: number
  earningPaise: number
  baseBeforeRange: Record<string, number>
}

/** Deliveries confirmed by the app but not yet reflected by the server summary. */
const pendingDeliveryCredits = new Map<string, PendingCredit>()
const rawEarningsBase = new Map<string, unknown>()
const IST_OFFSET_MS = 5.5 * 3600_000
const DAY_MS = 86400_000
const istDayNumber = (at: Date) => Math.floor((at.getTime() + IST_OFFSET_MS) / DAY_MS)

function creditInRange(c: PendingCredit, range: string) {
  const at = new Date(c.deliveredAt)
  if (Number.isNaN(+at)) return false
  const day = istDayNumber(at)
  const today = istDayNumber(new Date())
  if (range === 'today') return day === today
  if (range === 'yesterday') return day === today - 1
  if (range === 'week') {
    const weekday = new Date(today * DAY_MS).getUTCDay() // 0=Sun..6=Sat
    return day >= today - ((weekday + 6) % 7) && day <= today
  }
  const dt = new Date(day * DAY_MS)
  const todayDt = new Date(today * DAY_MS)
  if (range === 'month') return dt.getUTCFullYear() === todayDt.getUTCFullYear() && dt.getUTCMonth() === todayDt.getUTCMonth()
  if (range === 'year') {
    const at = new Date(c.deliveredAt)
    if (Number.isNaN(+at)) return false
    const day = istDayNumber(at)
    const today = istDayNumber(new Date())
    const now = new Date()
    const currentYear = now.getFullYear()
    const jan1Utc = new Date(Date.UTC(currentYear, 0, 1))
    const jan1Day = istDayNumber(jan1Utc)
    return day >= jan1Day && day <= today
  }
  return true
}

const expectedServerNet = (c: PendingCredit, range: string) =>
  (c.baseBeforeRange[range] ?? 0) + c.earningPaise

function reconcilePendingCredits(range: string, raw: unknown) {
  const net = earningsSummary(raw)?.net_paise ?? 0
  for (const [id, c] of pendingDeliveryCredits) {
    if (creditInRange(c, range) && net >= expectedServerNet(c, range)) {
      pendingDeliveryCredits.delete(id)
    }
  }
  rawEarningsBase.set(range, raw)
}

/** Called immediately after a successful delivery so earnings update at once,
 *  even when the summary endpoint is slow, stale, or fails. Pending credits are
 *  removed automatically once a fresh server summary includes them. */
export function recordDeliveryCredit(o: { id: string; pay_base_paise?: number; pay_distance_paise?: number; tip_paise?: number }) {
  const base = o.pay_base_paise ?? 0
  const distance = o.pay_distance_paise ?? 0
  const tip = o.tip_paise ?? 0
  const earning = base + distance + tip
  if (o.id && earning > 0) {
    const before: Record<string, number> = {
      today: earningsSummary(rawEarningsBase.get('today'))?.net_paise ?? 0,
    }
    for (const [r, raw] of rawEarningsBase) {
      before[r] = earningsSummary(raw)?.net_paise ?? 0
    }
    pendingDeliveryCredits.set(o.id, {
      id: o.id,
      deliveredAt: new Date().toISOString(),
      basePaise: base,
      distancePaise: distance,
      tipPaise: tip,
      earningPaise: earning,
      baseBeforeRange: before,
    })
  }
  notifyEarningsChanged()
}

/** Accept both Node (snake_case) and Spring (camelCase) earnings responses,
 *  merging any just-completed deliveries for the requested range. */
export function earningsSummary(raw: unknown, range?: string): EarningsSummary | null {
  if (!raw || typeof raw !== 'object') return null
  const d = raw as Record<string, any>
  const pick = (camel: string, snake: string, fallback = 0) =>
    d[camel] ?? d[snake] ?? fallback
  const out: EarningsSummary = {
    range: d.range ?? range ?? 'today',
    net_paise: pick('netPaise', 'net_paise'),
    base_paise: pick('basePaise', 'base_paise'),
    distance_paise: pick('distancePaise', 'distance_paise'),
    extras_paise: pick('extrasPaise', 'extras_paise'),
    deliveries: pick('deliveries', 'deliveries'),
    byHour: Array.isArray(d.byHour) ? d.byHour.map((x) => ({ ...x })) : [],
    availableBalancePaise: pick('availableBalancePaise', 'available_balance_paise'),
    nextWeeklyPayoutAt: d.nextWeeklyPayoutAt ?? d.next_weekly_payout_at ?? '',
  }
  if (range) {
    let net = 0, baseP = 0, distP = 0, extrasP = 0, count = 0, balance = 0
    for (const c of pendingDeliveryCredits.values()) {
      balance += c.earningPaise
      if (!creditInRange(c, range)) continue
      baseP += c.basePaise
      distP += c.distancePaise
      extrasP += c.tipPaise
      net += c.earningPaise
      count += 1
      const hour = new Date(new Date(c.deliveredAt).getTime() + IST_OFFSET_MS).getUTCHours()
      const bucket = out.byHour.find((x) => x.hour === hour)
      if (bucket) bucket.paise += c.earningPaise
      else out.byHour.push({ hour, paise: c.earningPaise })
    }
    out.net_paise += net
    out.base_paise += baseP
    out.distance_paise += distP
    out.extras_paise += extrasP
    out.deliveries += count
    out.availableBalancePaise += balance
    out.byHour.sort((a, b) => a.hour - b.hour)
  }

  // Ensure breakdown values are populated when the API does not provide
  // individual base/distance/extras components. Use pending delivery credits
  // as the source of truth for the earnings breakdown.
  if (range && out.net_paise > 0 && (out.base_paise === 0 || out.distance_paise === 0 || out.extras_paise === 0)) {
    const apiHasBase = d?.basePaise !== undefined || d?.base_paise !== undefined
    const apiHasDist = d?.distancePaise !== undefined || d?.distance_paise !== undefined
    const apiHasExtras = d?.extrasPaise !== undefined || d?.extras_paise !== undefined

    if (!apiHasBase || !apiHasDist || !apiHasExtras) {
      // API did not provide breakdown components; use pending credits
      let baseP = 0, distP = 0, extrasP = 0, cnt = 0
      for (const c of pendingDeliveryCredits.values()) {
        if (creditInRange(c, range)) {
          baseP += c.basePaise
          distP += c.distancePaise
          extrasP += c.tipPaise
          cnt += 1
        }
      }
      if (cnt > 0) {
        out.base_paise = out.base_paise === 0 ? baseP : out.base_paise + baseP
        out.distance_paise = out.distance_paise === 0 ? distP : out.distance_paise + distP
        out.extras_paise = out.extras_paise === 0 ? extrasP : out.extras_paise + extrasP
        out.deliveries = out.deliveries + cnt
      }
    }
  }

  return out
}

/** Earnings summary for a period, automatically refreshed on delivery and foreground. */
export function useEarningsSummary(range: string) {
  const onData = useCallback((d: unknown) => reconcilePendingCredits(range, d), [range])
  const q = useApi<unknown>(`/v1/earnings/summary?range=${range}`, onData)
  const reload = q.reload
  useEffect(() => {
    const refresh = () => { if (document.visibilityState !== 'hidden') void reload() }
    window.addEventListener('focus', refresh)
    window.addEventListener('pageshow', refresh)
    document.addEventListener('visibilitychange', refresh)
    const off = onEarningsChanged(refresh)
    return () => {
      window.removeEventListener('focus', refresh)
      window.removeEventListener('pageshow', refresh)
      document.removeEventListener('visibilitychange', refresh)
      off()
    }
  }, [reload])
  return { ...q, summary: earningsSummary(q.data, range) }
}

// ---------------- formatting ----------------
/** 8500 → "₹85", 124050 → "₹1,240.50"; `fixed` always shows paise. */
export function inr(paise: number | null | undefined, fixed = false) {
  const r = (paise ?? 0) / 100
  const s = Math.abs(r).toLocaleString('en-IN', { minimumFractionDigits: fixed || r % 1 ? 2 : 0, maximumFractionDigits: 2 })
  return (r < 0 ? '–₹' : '₹') + s
}
export const signedInr = (paise: number) => (paise >= 0 ? '+' : '') + inr(paise)
export const initials = (name?: string | null) => (name ?? '').split(/\s+/).filter(Boolean).slice(0, 2).map((w) => w[0]!.toUpperCase()).join('') || '··'
export const firstName = (name?: string | null) => (name ?? '').split(/\s+/)[0] ?? ''
const IST = 'Asia/Kolkata'
export const time = (iso?: string | null) => (iso ? new Date(iso).toLocaleTimeString('en-IN', { hour: 'numeric', minute: '2-digit', timeZone: IST }) : '')
export const date = (iso?: string | null, opts: Intl.DateTimeFormatOptions = { day: 'numeric', month: 'short' }) =>
  iso ? new Date(iso).toLocaleDateString('en-IN', { ...opts, timeZone: IST }) : ''
export const greeting = () => {
  const h = Number(new Date().toLocaleString('en-IN', { hour: 'numeric', hour12: false, timeZone: IST }))
  return h < 12 ? 'Good morning' : h < 17 ? 'Good afternoon' : 'Good evening'
}
export const maskPhone = (e164?: string | null) => {
  const d = (e164 ?? '').replace(/^\+91/, '')
  return d.length === 10 ? `+91 ${d.slice(0, 5)} •••${d.slice(-2)}` : e164 ?? ''
}