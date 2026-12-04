import type { FastifyInstance, FastifyRequest } from 'fastify'
import { randomUUID, timingSafeEqual } from 'node:crypto'
import { z } from 'zod'
import { config } from '../config.js'
import { one, query, tx, type Db } from '../db.js'
import { AppError, parse } from '../lib/errors.js'
import { numericCode, sha256 } from '../lib/crypto.js'
import { phoneSchema } from './auth.js'

/**
 * Seller → Delivery Partner ingestion.
 *
 * This is intentionally separate from the partner app auth (`/v1/me`): the
 * Seller app is a server-to-server client and authenticates with a shared
 * ingest key, never a partner JWT. Every partner-internal value (hub, crate
 * weights, distance, pay, hand-over code) is derived here so the seller never
 * has to know it.
 */

const sellerOrder = z.object({
  source: z.string().max(40).optional(),
  seller_order_id: z.string().trim().min(1).max(64),
  seller_id: z.string().trim().min(1).max(128),
  seller: z
    .object({
      business_name: z.string().trim().max(120).optional(),
      phone: z.string().trim().max(20).optional(),
      pickup_address: z.string().trim().max(300).optional(),
      pickup_latitude: z.number().min(-90).max(90).optional(),
      pickup_longitude: z.number().min(-180).max(180).optional(),
    })
    .optional(),
  customer: z.object({
    name: z.string().trim().min(2).max(80),
    phone: phoneSchema,
  }),
  delivery: z.object({
    address: z.string().trim().min(8).max(300),
    latitude: z.number().min(-90).max(90).optional(),
    longitude: z.number().min(-180).max(180).optional(),
    instructions: z.string().trim().max(300).optional(),
    scheduled_date: z.string().trim().max(10).optional(),
    scheduled_slot: z.string().trim().max(40).nullable().optional(),
  }),
  items: z
    .array(
      z.object({
        seller_item_id: z.string().trim().max(64).optional(),
        product_id: z.string().trim().max(64).optional(),
        product_name: z.string().trim().min(1).max(120),
        quantity: z.number().int().positive().max(10_000),
        unit: z.string().trim().max(20).optional(),
        rate: z.number().min(0).max(1_000_000),
        total_price: z.number().min(0).max(10_000_000),
        weight_grams: z.number().int().positive().max(100_000).optional(),
      }),
    )
    .min(1)
    .max(100),
  amounts: z
    .object({
      subtotal: z.number().min(0).optional(),
      delivery_charges: z.number().min(0).optional(),
      total: z.number().min(0).optional(),
      currency: z.string().trim().max(8).optional(),
    })
    .optional(),
  order: z
    .object({
      pickup_type: z.string().trim().max(20).optional(),
      seller_status: z.string().trim().max(20).optional(),
      confirmed_at: z.string().trim().max(40).optional(),
      placed_at: z.string().trim().max(40).optional(),
    })
    .optional(),
})

type SellerOrderBody = z.infer<typeof sellerOrder>

async function requireSellerKey(req: FastifyRequest) {
  const expected = config.SELLER_INGEST_API_KEY
  if (!expected) {
    throw new AppError(
      503,
      'SELLER_INGEST_NOT_CONFIGURED',
      'This partner backend has no seller ingest key configured.',
    )
  }
  const provided = req.headers['x-seller-api-key']
  if (typeof provided !== 'string' || !safeEqual(provided, expected)) {
    throw new AppError(401, 'UNAUTHENTICATED', 'A valid seller ingest key is required.')
  }
}

function safeEqual(a: string, b: string) {
  const left = Buffer.from(a)
  const right = Buffer.from(b)
  return left.length === right.length && timingSafeEqual(left, right)
}

type Hub = { id: string; lat: number; lng: number }

async function resolveHub(db: Db): Promise<Hub> {
  if (config.SELLER_DEFAULT_HUB_ID) {
    const hub = await one<Hub>(
      `SELECT id, lat, lng FROM hubs WHERE id = $1 AND is_active`,
      [config.SELLER_DEFAULT_HUB_ID],
      db,
    )
    if (!hub) throw new AppError(409, 'HUB_NOT_FOUND', 'SELLER_DEFAULT_HUB_ID is not an active hub')
    return hub
  }
  const hub = await one<Hub>(
    `SELECT id, lat, lng FROM hubs WHERE is_active ORDER BY created_at LIMIT 1`,
    [],
    db,
  )
  if (!hub) throw new AppError(409, 'HUB_NOT_CONFIGURED', 'Create an active hub or set SELLER_DEFAULT_HUB_ID')
  return hub
}

/** Nominatim is free and needs no key; the caller must send a real UA. */
async function geocode(address: string): Promise<{ lat: number; lng: number } | null> {
  const url = new URL('https://nominatim.openstreetmap.org/search')
  url.searchParams.set('q', address)
  url.searchParams.set('format', 'json')
  url.searchParams.set('limit', '1')
  url.searchParams.set('countrycodes', 'in')

  const controller = new AbortController()
  const timer = setTimeout(() => controller.abort(), 6_000)
  try {
    const res = await fetch(url, {
      headers: { 'User-Agent': 'vpnexues-partner-seller-ingest/1.0' },
      signal: controller.signal,
    })
    if (!res.ok) return null
    const rows = (await res.json()) as Array<{ lat?: string; lon?: string }>
    const row = rows[0]
    if (!row?.lat || !row?.lon) return null
    const lat = Number(row.lat)
    const lng = Number(row.lon)
    if (!Number.isFinite(lat) || !Number.isFinite(lng)) return null
    return { lat, lng }
  } catch {
    return null
  } finally {
    clearTimeout(timer)
  }
}

function haversineKm(aLat: number, aLng: number, bLat: number, bLng: number) {
  const rad = Math.PI / 180
  const dLat = (bLat - aLat) * rad
  const dLng = (bLng - aLng) * rad
  const h =
    Math.sin(dLat / 2) ** 2 +
    Math.cos(aLat * rad) * Math.cos(bLat * rad) * Math.sin(dLng / 2) ** 2
  return 2 * 6371 * Math.asin(Math.sqrt(h))
}

function scheduledFor(date?: string): string | null {
  if (!date || !/^\d{4}-\d{2}-\d{2}$/.test(date)) return null
  // The seller app sends a date, not a slot. 10:00 IST is an explicit,
  // documented assumption rather than a made-up "ASAP" trip.
  return `${date}T10:00:00+05:30`
}

function crateWeight(item: SellerOrderBody['items'][number]) {
  return Math.max(1, Math.round(item.weight_grams ?? 1000))
}

/**
 * Every active partner in the hub whose delivery radius covers the drop.
 * The configured broadcast radius (default 7 km) is used as the floor so a
 * partner who has not set a preference still receives nearby orders.
 */
async function findEligiblePartners(hubId: string, distanceKm: number, db: Db) {
  return query<{ id: string }>(
    `SELECT id FROM partners
      WHERE hub_id = $1
        AND status = 'active'
        AND $2::numeric <= GREATEST(COALESCE(delivery_radius_km, 5), $3::int)`,
    [hubId, distanceKm, config.SELLER_BROADCAST_RADIUS_KM],
    db,
  )
}

export default async function sellerRoutes(app: FastifyInstance) {
  app.post('/orders', { preHandler: requireSellerKey }, async (req, reply) => {
    req.log.info('seller ingest: key ok')
    const body = parse(sellerOrder, req.body)
    req.log.info('seller ingest: body ok')

    const existing = await one<{ id: string; order_code: string; status: string }>(
      `SELECT id, order_code, status FROM orders
       WHERE seller_id = $1 AND seller_order_id = $2`,
      [body.seller_id, body.seller_order_id],
    )
    if (existing) {
      reply.status(200)
      return {
        delivery_order_id: existing.id,
        order_code: existing.order_code,
        status: existing.status,
        idempotent: true,
      }
    }

    let lat = body.delivery.latitude
    let lng = body.delivery.longitude
    if (lat == null || lng == null) {
      const found = await geocode(body.delivery.address)
      if (!found) {
        throw new AppError(
          422,
          'MISSING_DROP_COORDINATES',
          'The delivery address could not be geocoded. Supply delivery.latitude/longitude.',
        )
      }
      lat = found.lat
      lng = found.lng
    }

    let created: Awaited<ReturnType<typeof createOrder>>
    try {
      created = await createOrder(body, lat!, lng!)
    } catch (error: any) {
      // A concurrent retry can lose the unique-index race. Return the row
      // the winner created instead of a non-retryable 409.
      if (error?.code === '23505') {
        const row = await one<{ id: string; order_code: string; status: string }>(
          `SELECT id, order_code, status FROM orders
           WHERE seller_id = $1 AND seller_order_id = $2`,
          [body.seller_id, body.seller_order_id],
        )
        if (row) {
          reply.status(200)
          return {
            delivery_order_id: row.id,
            order_code: row.order_code,
            status: row.status,
            idempotent: true,
          }
        }
      }
      throw error
    }

    reply.status(201)
    return created
  })

  /**
   * Seller confirms the package handover with the 4-digit code shown in the
   * partner app. The order must already be claimed by a partner; the first
   * successful call moves it to `picked_up`, and later calls are idempotent.
   */
  app.post('/orders/:id/handover', { preHandler: requireSellerKey }, async (req) => {
    const { id } = parse(z.object({ id: z.uuid() }), req.params)
    const body = parse(
      z.object({
        code: z.string().regex(/^\d{4}$/),
        seller_order_id: z.string().trim().min(1).max(64).optional(),
      }),
      req.body,
    )

    return tx(async (db) => {
      const order = await one<{
        id: string
        seller_id: string
        seller_order_id: string
        status: string
        partner_id: string | null
      }>(
        `SELECT id, seller_id, seller_order_id, status, partner_id
         FROM orders WHERE id = $1 FOR UPDATE`,
        [id],
        db,
      )
      if (!order) {
        throw new AppError(404, 'ORDER_NOT_FOUND', 'This delivery order does not exist.')
      }
      if (body.seller_order_id && order.seller_order_id !== body.seller_order_id) {
        throw new AppError(404, 'ORDER_NOT_FOUND', 'This delivery order belongs to a different seller order.')
      }
      if (body.code !== config.SELLER_SAMPLE_HANDOVER_CODE) {
        throw new AppError(400, 'CODE_INVALID', 'That handover code is not correct.')
      }
      if (!order.partner_id) {
        throw new AppError(409, 'NO_PARTNER_ASSIGNED', 'No delivery partner has accepted this order yet.')
      }
      if (['picked_up', 'arrived', 'delivered'].includes(order.status)) {
        return { status: order.status, idempotent: true }
      }
      if (!['assigned', 'accepted', 'at_pickup'].includes(order.status)) {
        throw new AppError(409, 'BAD_ORDER_STATE', `Order is ${order.status}; it cannot be handed over`)
      }

      await query(
        `UPDATE orders
         SET status = 'picked_up', picked_up_at = COALESCE(picked_up_at, now())
         WHERE id = $1`,
        [id],
        db,
      )
      await query(
        `INSERT INTO order_events (order_id, status, actor, note)
         VALUES ($1, 'picked_up', $2, $3)`,
        [id, `seller:${order.seller_id}`, 'Seller confirmed handover with OTP'],
        db,
      )
      return { status: 'picked_up', handover_code: body.code }
    })
  })
}

async function createOrder(body: SellerOrderBody, lat: number, lng: number) {
  const instructions = body.delivery.instructions || null
  return tx(async (db) => {
    const hub = await resolveHub(db)
    const distance = Math.max(
      0.1,
      Math.min(100, Math.round(haversineKm(hub.lat, hub.lng, lat, lng) * 100) / 100),
    )
    const eta = Math.min(600, Math.max(10, Math.ceil((distance / 20) * 60)))
    const id = randomUUID()
    const code = config.TRIAL_MODE ? config.SELLER_SAMPLE_HANDOVER_CODE : numericCode(4)
    const payDistance = Math.round(distance * config.SELLER_DISTANCE_PAISE_PER_KM)

    const order = await one<{ id: string; order_code: string; status: string }>(
      `INSERT INTO orders (id, order_code, hub_id, status, customer_name, customer_phone,
         drop_address, drop_lat, drop_lng, drop_instructions, leave_at_door, delivery_code_hash,
         distance_km, eta_minutes, scheduled_for, pay_base_paise, pay_distance_paise, tip_paise,
         seller_order_id, seller_id)
       VALUES ($1, 'VPN-' || nextval('order_number_seq'), $2, 'created', $3, $4,
         $5, $6, $7, $8, false, $9,
         $10, $11, $12, $13, $14, 0,
         $15, $16)
       RETURNING id, order_code, status`,
      [
        id,
        hub.id,
        body.customer.name,
        body.customer.phone,
        body.delivery.address,
        lat,
        lng,
        instructions,
        sha256(`${id}:${code}`),
        distance,
        eta,
        scheduledFor(body.delivery.scheduled_date),
        config.SELLER_BASE_PAY_PAISE,
        payDistance,
        body.seller_order_id,
        body.seller_id,
      ],
      db,
    )
    if (!order) throw new AppError(500, 'ORDER_NOT_CREATED', 'The order could not be created')

    const tag = sha256(id).slice(0, 8).toUpperCase()
    for (const [index, item] of body.items.entries()) {
      await query(
        `INSERT INTO order_crates (order_id, position, label, weight_grams, qr_code)
         VALUES ($1, $2, $3, $4, $5)`,
        [
          id,
          index + 1,
          item.product_name.slice(0, 60),
          crateWeight(item),
          `VPN-CRATE-${tag}-${index + 1}`,
        ],
        db,
      )
    }

    await query(
      `INSERT INTO order_events (order_id, status, actor, note)
       VALUES ($1, 'created', $2, $3)`,
      [id, `seller:${body.seller_id}`, `Seller order ${body.seller_order_id}`],
      db,
    )

    // The order stays `created` with no partner_id. It is exposed to every
    // eligible partner in the hub (see orders.ts) and each gets a notification;
    // the first to accept claims it atomically.
    const partners =
      config.SELLER_BROADCAST_RADIUS_KM > 0
        ? await findEligiblePartners(hub.id, distance, db)
        : []
    const earnings = (config.SELLER_BASE_PAY_PAISE + payDistance) / 100
    for (const partner of partners) {
      await query(
        `INSERT INTO notifications (partner_id, category, title, body, action_url)
         VALUES ($1, 'order', $2, $3, $4)`,
        [
          partner.id,
          `New order nearby · #${order.order_code}`,
          `${body.customer.name} · ${distance} km · ₹${earnings}`,
          `/orders/${id}`,
        ],
        db,
      )
    }

    // The hand-over code is the customer's proof of delivery; it is stored
    // hashed and must never travel back to the seller app.
    return {
      delivery_order_id: order.id,
      order_code: order.order_code,
      status: order.status,
      notified_partners: partners.length,
      distance_km: distance,
      eta_minutes: eta,
    }
  })
}
