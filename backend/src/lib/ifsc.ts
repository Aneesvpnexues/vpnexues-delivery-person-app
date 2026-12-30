import { config } from '../config.js'
import { AppError } from './errors.js'

export type IfscLookupResult = { bankName: string; branch: string }

const IFSC_PATTERN = /^[A-Z]{4}0[A-Z0-9]{6}$/
const cache = new Map<string, IfscLookupResult>()

function normalize(raw: unknown): string {
  const value = typeof raw === 'string' ? raw.trim().toUpperCase() : ''
  if (!value) throw new AppError(400, 'INVALID_IFSC', 'Enter a valid IFSC')
  if (!IFSC_PATTERN.test(value)) {
    throw new AppError(400, 'INVALID_IFSC', 'Enter a valid 11-character IFSC')
  }
  return value
}

function text(source: Record<string, unknown>, keys: string[]): string {
  for (const key of keys) {
    const value = source[key]
    if (typeof value === 'string' && value.trim()) return value.trim()
  }
  return ''
}

/**
 * Resolve an IFSC code to its bank name and branch through a public IFSC API.
 * Successful lookups are cached in memory since IFSC mappings rarely change.
 */
export async function lookupIfsc(raw: unknown, fetchImpl: typeof fetch = fetch): Promise<IfscLookupResult> {
  const ifsc = normalize(raw)
  const cached = cache.get(ifsc)
  if (cached) return cached

  const baseUrl = config.IFSC_API_BASE_URL.replace(/\/+$/, '')
  let response: Response
  try {
    response = await fetchImpl(`${baseUrl}/${encodeURIComponent(ifsc)}`, {
      method: 'GET',
      headers: { Accept: 'application/json', 'User-Agent': 'vpnexues-partner-api' },
      signal: AbortSignal.timeout(8000),
    })
  } catch {
    throw new AppError(503, 'IFSC_LOOKUP_FAILED', 'Could not verify this IFSC code. Please try again.')
  }

  if (response.status === 404) {
    throw new AppError(404, 'IFSC_NOT_FOUND', 'No bank found for this IFSC code')
  }
  if (!response.ok) {
    throw new AppError(503, 'IFSC_LOOKUP_FAILED', 'Could not verify this IFSC code. Please try again.')
  }

  let body: unknown
  try {
    body = await response.json()
  } catch {
    throw new AppError(503, 'IFSC_LOOKUP_FAILED', 'Could not verify this IFSC code. Please try again.')
  }
  const data = body && typeof body === 'object' ? (body as Record<string, unknown>) : {}
  const bankName = text(data, ['BANK', 'BANKNAME', 'bankName', 'bank'])
  const branch = text(data, ['BRANCH', 'branch'])
  if (!bankName) {
    throw new AppError(404, 'IFSC_NOT_FOUND', 'No bank found for this IFSC code')
  }
  const result = { bankName, branch }
  cache.set(ifsc, result)
  return result
}
