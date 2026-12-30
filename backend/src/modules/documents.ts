import type { FastifyInstance } from 'fastify'
import { randomUUID } from 'node:crypto'
import { z } from 'zod'
import { one, query, tx } from '../db.js'
import { ALLOWED_UPLOAD_TYPES, presignUpload, verifyUpload, readUpload, type UploadContentType } from '../aws/s3.js'
import { AppError, parse } from '../lib/errors.js'
import { partnerId } from '../lib/auth.js'

const docTypes = ['aadhaar', 'pan', 'driving_licence', 'vehicle_rc', 'vehicle_insurance', 'pucc', 'police_verification', 'selfie'] as const
export const REQUIRED_DOCS: readonly string[] = ['aadhaar', 'pan', 'driving_licence', 'vehicle_rc', 'vehicle_insurance', 'selfie']
/** Bicycles have no registration, fuel or motor vehicle documents to verify. */
export const BICYCLE_REQUIRED_DOCS: readonly string[] = ['aadhaar', 'pan', 'selfie']
export function requiredDocsForVehicle(vehicleType?: string | null): readonly string[] {
  return vehicleType === 'bicycle' ? BICYCLE_REQUIRED_DOCS : REQUIRED_DOCS
}

/** Effective vehicle type: the saved vehicle wins over the signup preference. */
export async function partnerVehicleType(pid: string, db?: Parameters<typeof one>[2]): Promise<string | null> {
  const row = await one<{ vehicle_type: string | null }>(
    `SELECT COALESCE(v.type, p.vehicle_type)::text AS vehicle_type
       FROM partners p LEFT JOIN vehicles v ON v.partner_id = p.id WHERE p.id = $1`,
    [pid], db,
  )
  return row?.vehicle_type ?? null
}

/** Mask anything but the last 4 characters: "123456784821" → "XXXX XXXX 4821". */
const mask = (n: string) => {
  const s = n.replace(/\s/g, '')
  return ('X'.repeat(Math.max(0, s.length - 4)) + s.slice(-4)).replace(/(.{4})(?=.)/g, '$1 ')
}

/** Documents, government ID and vehicle — /v1/documents and /v1/vehicle. */
export default async function documentRoutes(app: FastifyInstance) {
  app.addHook('preHandler', app.authenticate)

  /** My documents / Verification dashboard: every document + overall progress. */
  app.get('/documents', async (req) => {
    const pid = partnerId(req)
    const requiredDocs = requiredDocsForVehicle(await partnerVehicleType(pid))
    const docs = await query(
      `SELECT id, type, status, number_masked, source, valid_until, rejection_reason, submitted_at, reviewed_at,
              (valid_until IS NOT NULL AND valid_until < current_date + 30) AS expiring_soon
        , (SELECT json_build_object('id', v.id, 'status', v.status, 'rejection_reason', v.rejection_reason, 'valid_until', v.valid_until)
                 FROM document_versions v WHERE v.document_id = partner_documents.id AND v.status IN ('in_review','rejected') AND v.submitted_at > coalesce(partner_documents.submitted_at, partner_documents.created_at)
                 ORDER BY v.submitted_at DESC LIMIT 1) AS renewal
       FROM partner_documents WHERE partner_id = $1 ORDER BY type`,
      [pid],
    )
    const verified = docs.filter((d) => d.status === 'verified').length
    return {
      documents: docs,
      verifiedCount: verified,
      requiredCount: requiredDocs.length,
      missing: requiredDocs.filter((t) => !docs.some((d) => d.type === t)),
      requiredDocuments: requiredDocs,
    }
  })

  /**
   * Step 1 of an upload: get a presigned S3 PUT URL. The app PUTs the file directly to S3,
   * then calls POST /documents/:type/submit with the returned key(s).
   */
  app.post('/documents/:type/upload-url', async (req) => {
    const { type } = parse(z.object({ type: z.enum(docTypes) }), req.params)
    const { contentType, side } = parse(z.object({
      contentType: z.enum(Object.keys(ALLOWED_UPLOAD_TYPES) as [UploadContentType, ...UploadContentType[]]),
      side: z.enum(['front', 'back', 'single']).default('single'),
    }), req.body)
    const key = `partners/${partnerId(req)}/documents/${type}/${side}-${randomUUID()}.${ALLOWED_UPLOAD_TYPES[contentType]}`
    return presignUpload(key, contentType)
  })

  /** Step 2: submit the document for review (Upload / Take buttons, Government ID → Submit). */
  app.post('/documents/:type/submit', async (req, reply) => {
    const { type } = parse(z.object({ type: z.enum(docTypes) }), req.params)
    const b = parse(z.object({
      s3Keys: z.array(z.string().min(5)).min(1).max(2),
      number: z.string().trim().min(4).max(30).optional(),
      validUntil: z.iso.date().optional(),
      consent: z.literal(true, { message: 'Consent is required for identity verification' }).optional(),
    }), req.body)
    const pid = partnerId(req)
    // Keys must be inside this partner's own prefix — stops one partner attaching another's files.
    if (b.s3Keys.some((k) => !k.startsWith(`partners/${pid}/documents/${type}/`))) throw new AppError(400, 'BAD_S3_KEY', 'Upload the file with an upload URL first')
    if ((type === 'aadhaar' || type === 'pan') && !b.consent) throw new AppError(400, 'CONSENT_REQUIRED', 'Consent is required for e-KYC')

    const doc = await tx(async (db) => {
      // Serialize all submissions for this partner, including first submissions.
      await query('SELECT id FROM partners WHERE id = $1 FOR UPDATE', [pid], db)
      const existing = await one(`SELECT *, valid_until < current_date AS expired FROM partner_documents
        WHERE partner_id = $1 AND type = $2 FOR UPDATE`, [pid, type], db)
      if (existing?.status === 'in_review') throw new AppError(409, 'REVIEW_PENDING', 'This document is already in review')
      const renewal = existing?.status === 'verified' || existing?.status === 'expired'
      if (renewal && (type !== 'driving_licence' || !existing.expired))
        throw new AppError(409, 'CORRECTION_REQUIRED', 'Request a correction through support')
      if (renewal && (!b.validUntil || b.validUntil <= new Date().toISOString().slice(0, 10)))
        throw new AppError(400, 'INVALID_EXPIRY', 'Enter a future licence expiry date')
      if (renewal && await one("SELECT id FROM document_versions WHERE document_id = $1 AND status = 'in_review'", [existing.id], db))
        throw new AppError(409, 'REVIEW_PENDING', 'A renewal is already in review')
      if (new Set(b.s3Keys).size !== b.s3Keys.length || b.s3Keys.some(k => !/^(front|back|single)-[0-9a-f-]{36}\.(jpg|png|pdf)$/.test(k.split('/').pop()!) || k !== `partners/${pid}/documents/${type}/${k.split('/').pop()}`))
        throw new AppError(400, 'BAD_S3_KEY', 'Upload a new file first')
      const used = await one(`SELECT id FROM partner_documents WHERE s3_keys && $1::text[]
        UNION ALL SELECT id FROM document_versions WHERE s3_keys && $1::text[] LIMIT 1`, [b.s3Keys], db)
      if (used) throw new AppError(409, 'FILE_ALREADY_SUBMITTED', 'Upload a new file')
      await Promise.all(b.s3Keys.map(verifyUpload))
      if (renewal) {
        const version = await one(`INSERT INTO document_versions (document_id,s3_keys,number_masked,valid_until,status)
          VALUES ($1,$2,$3,$4,'in_review') RETURNING id,status,valid_until,submitted_at`,
          [existing.id,b.s3Keys,b.number ? mask(b.number) : null,b.validUntil], db)
        await query("INSERT INTO document_events (document_id,status,note) VALUES ($1,'in_review','Licence renewal submitted')", [existing.id], db)
        return { ...version, type, document_id: existing.id }
      }
      if (existing) await query(`INSERT INTO document_versions (document_id,s3_keys,number_masked,valid_until,status,rejection_reason,submitted_at,reviewed_at,reviewed_by)
        SELECT id,s3_keys,number_masked,valid_until,status,rejection_reason,coalesce(submitted_at,created_at),reviewed_at,reviewed_by
        FROM partner_documents WHERE id = $1`, [existing.id], db)
      const d = await one(
        `INSERT INTO partner_documents (partner_id, type, status, number_masked, s3_keys, valid_until, submitted_at, rejection_reason)
         VALUES ($1, $2, 'in_review', $3, $4, $5, now(), NULL)
         ON CONFLICT (partner_id, type) DO UPDATE SET status = 'in_review', number_masked = EXCLUDED.number_masked,
           s3_keys = EXCLUDED.s3_keys, valid_until = EXCLUDED.valid_until, submitted_at = now(), rejection_reason = NULL, reviewed_at = NULL
         RETURNING id, type, status, number_masked, valid_until, submitted_at`,
        [pid, type, b.number ? mask(b.number) : null, b.s3Keys, b.validUntil ?? null], db,
      )
      await query(`INSERT INTO document_events (document_id, status) VALUES ($1, 'in_review')`, [d.id], db)
      await query(`UPDATE partners SET kyc_status = 'in_review' WHERE id = $1 AND kyc_status = 'not_started'`, [pid], db)
      return d
    })
    reply.status(201)
    return doc
  })

  /** Delete an uploaded document so the partner can re-upload. */
  app.delete('/documents/:idOrType', async (req) => {
    const raw = String((req.params as { idOrType?: string }).idOrType ?? '')
    if (z.uuid().safeParse(raw).success) {
      throw new AppError(409, 'DOCUMENT_IMMUTABLE', 'Submitted documents cannot be deleted')
    }
    const { type } = parse(z.object({ type: z.enum(docTypes) }), { type: raw })
    const pid = partnerId(req)
    await tx(async (db) => {
      await query(`DELETE FROM document_events WHERE document_id IN (SELECT id FROM partner_documents WHERE partner_id = $1 AND type = $2)`, [pid, type], db)
      await query(`DELETE FROM partner_documents WHERE partner_id = $1 AND type = $2`, [pid, type], db)
      await query(`UPDATE partners SET kyc_status = 'not_started' WHERE id = $1 AND kyc_status = 'in_review' AND NOT EXISTS (SELECT 1 FROM partner_documents WHERE partner_id = $1 AND status IN ('in_review','verified'))`, [pid], db)
    })
    return { ok: true }
  })

  app.get('/documents/:id/files', async req => {
    const { id } = parse(z.object({ id: z.uuid() }), req.params)
    const d = await one<{s3_keys: string[]}>('SELECT s3_keys FROM partner_documents WHERE id=$1 AND partner_id=$2', [id, partnerId(req)])
    if (!d) throw new AppError(404,'NOT_FOUND','Document not found')
    return Promise.all(d.s3_keys.map(readUpload))
  })

  app.post('/documents/:id/correction', async (req, reply) => {
    const { id } = parse(z.object({ id: z.uuid() }), req.params)
    const b = parse(z.object({ reason: z.string().trim().min(3).max(80), description: z.string().trim().min(3).max(1000) }), req.body)
    if (/\d[\d\s-]{5,}\d|\b[A-Z]{5}\d{4}[A-Z]\b/i.test(b.reason + ' ' + b.description))
      throw new AppError(400, 'SENSITIVE_NUMBER', 'Remove document numbers from the request')
    const ticket = await tx(async db => {
      await query('SELECT id FROM partners WHERE id=$1 FOR UPDATE', [partnerId(req)], db)
      const doc = await one("SELECT id FROM partner_documents WHERE id = $1 AND partner_id = $2 AND status = 'verified' FOR UPDATE", [id, partnerId(req)], db)
      if (!doc) throw new AppError(404, 'NOT_FOUND', 'Verified document not found')
      const existing = await one("SELECT id,status FROM support_tickets WHERE document_id = $1 AND status IN ('open','waiting_on_partner')", [id], db)
      if (existing) return existing
      const t = await one("INSERT INTO support_tickets (partner_id,document_id,topic) VALUES ($1,$2,'Document correction') RETURNING id,status", [partnerId(req),id], db)
      await query("INSERT INTO support_messages (ticket_id,sender,body) VALUES ($1,'partner',$2)", [t!.id, b.reason + '\n' + b.description], db)
      return t
    })
    reply.status(201)
    return ticket
  })
  /** My vehicle screen. */
  app.get('/vehicle', async (req) => (await one(`SELECT * FROM vehicles WHERE partner_id = $1`, [partnerId(req)])) ?? null)

  app.put('/vehicle', async (req) => {
    const b = parse(z.object({
      type: z.enum(['motorbike', 'scooter', 'electric_scooter', 'bicycle']),
      registrationNumber: z.string().trim().optional().default(''),
      makeModel: z.string().trim().max(60).optional(),
      year: z.number().int().min(1990).max(2100).optional(),
      colour: z.string().trim().max(30).optional(),
      fuel: z.enum(['petrol', 'electric', 'cng', 'none']).optional(),
    }), req.body)
    const bicycle = b.type === 'bicycle'
    let registrationNumber = ''
    if (!bicycle) {
      registrationNumber = b.registrationNumber.toUpperCase()
      if (!/^[A-Z]{2}\s?\d{1,2}\s?[A-Z]{0,3}\s?\d{1,4}$/.test(registrationNumber)) {
        throw new AppError(400, 'INVALID_REGISTRATION', 'Enter a valid registration number')
      }
    }
    const fuel = bicycle ? 'none' : (b.fuel ?? null)
    const pid = partnerId(req)
    return tx(async (db) => {
      const saved = await one(
        `INSERT INTO vehicles (partner_id, type, registration_number, make_model, year, colour, fuel) VALUES ($1,$2,$3,$4,$5,$6,$7)
         ON CONFLICT (partner_id) DO UPDATE SET type = EXCLUDED.type, registration_number = EXCLUDED.registration_number,
           make_model = EXCLUDED.make_model, year = EXCLUDED.year, colour = EXCLUDED.colour, fuel = EXCLUDED.fuel
         RETURNING *`,
        [pid, b.type, registrationNumber, bicycle ? null : (b.makeModel ?? null), bicycle ? null : (b.year ?? null), b.colour ?? null, fuel], db,
      )
      await query('UPDATE partners SET vehicle_type = $2::vehicle_type WHERE id = $1', [pid, b.type], db)
      return saved!
    })
  })
}

