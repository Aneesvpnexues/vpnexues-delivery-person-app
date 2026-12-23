import test from 'node:test'
import assert from 'node:assert/strict'
import { createServer } from 'node:http'
import { randomUUID, createHash } from 'node:crypto'
import pg from 'pg'
import Fastify from 'fastify'

// Explicitly opt in using a disposable loopback database with all migrations applied.
const url = process.env.TEST_DOCUMENT_DATABASE_URL
test('document lifecycle on isolated PostgreSQL', { skip: !url }, async () => {
  const target = new URL(url!)
  assert.equal(target.hostname, '127.0.0.1')
  assert.match(target.pathname, /^\/vpn_test_[a-z0-9_]+$/)
  const server = createServer((req, res) => {
    res.setHeader('content-type', 'image/jpeg')
    res.setHeader('content-length', '4')
    res.end(req.method === 'HEAD' ? undefined : Buffer.from([255, 216, 255, 1]))
  })
  await new Promise<void>(resolve => server.listen(0, '127.0.0.1', resolve))
  const address = server.address()
  assert.ok(address && typeof address !== 'string')
  process.env.DATABASE_URL = url
  process.env.NODE_ENV = 'test'
  process.env.DB_SSL = 'false'
  process.env.S3_ENDPOINT = 'http://127.0.0.1:' + address.port
  process.env.S3_FORCE_PATH_STYLE = 'true'
  process.env.S3_DOCUMENTS_BUCKET = 'test-documents'
  process.env.S3_SSE = 'none'
  process.env.AWS_ACCESS_KEY_ID = 'local-test'
  process.env.AWS_SECRET_ACCESS_KEY = 'local-test'
  const { default: routes } = await import('../src/modules/documents.ts')
  const { default: adminRoutes } = await import('../src/modules/admin.ts')
  const { default: orderRoutes } = await import('../src/modules/orders.ts')
  const { registerErrorHandler } = await import('../src/lib/errors.ts')
  const { pool } = await import('../src/db.ts')
  const db = new pg.Pool({ connectionString: url })
  const app = Fastify()
  registerErrorHandler(app)
  app.decorate('authenticate', async (req) => {
    Object.assign(req, { user: { sub: String(req.headers['x-test-partner']) } })
  })
  const adminId = randomUUID()
  app.decorate('authenticateAdmin', async (req) => {
    Object.assign(req, { admin: { id: adminId, email: 'test@example.invalid', role: req.headers['x-test-role'] === 'support' ? 'support' : 'ops' } })
  })
  try {
    await app.register(routes, { prefix: '/v1' })
    await app.register(orderRoutes, { prefix: '/v1/orders' })
    await app.register(adminRoutes, { prefix: '/v1/admin' })
    await db.query("INSERT INTO admin_users(id,email,full_name,password_hash,role) VALUES ($1,'test@example.invalid','Test','unused','ops')", [adminId])
    const pid = randomUUID()
    await db.query(`INSERT INTO partners(id,partner_code,full_name,phone,city_id,vehicle_type,referral_code)
      SELECT $1::uuid,$2::text,'Test partner',$3::text,id,'motorbike',$2::text::citext FROM cities LIMIT 1`,
      [pid, 'TEST-' + pid, '+91' + String(Math.floor(Math.random() * 9000000000) + 1000000000)])
    const doc = await db.query(`INSERT INTO partner_documents(partner_id,type,status,valid_until,submitted_at)
      VALUES ($1,'driving_licence','verified',current_date-1,now()) RETURNING id`, [pid])
    const id = doc.rows[0].id
    const headers = { 'x-test-partner': pid }
    const key = `partners/${pid}/documents/driving_licence/single-${randomUUID()}.jpg`
    const submit = (validUntil: string) => app.inject({ method: 'POST', url: '/v1/documents/driving_licence/submit',
      headers, payload: { s3Keys: [key], validUntil } })
    await db.query('UPDATE partner_documents SET valid_until=current_date+1 WHERE id=$1', [id])
    assert.equal((await submit('2099-01-01')).statusCode, 409)
    await db.query('UPDATE partner_documents SET valid_until=current_date-1 WHERE id=$1', [id])
    assert.equal((await app.inject({ method: 'DELETE', url: '/v1/documents/' + id, headers })).statusCode, 409)
    assert.equal((await app.inject({ method: 'POST', url: '/v1/documents/' + id + '/correction',
      headers: { 'x-test-partner': randomUUID() }, payload: { reason: 'Spelling', description: 'Please review' } })).statusCode, 404)
    const correction = () => app.inject({ method: 'POST', url: '/v1/documents/' + id + '/correction',
      headers, payload: { reason: 'Spelling', description: 'Please review' } })
    const a = await correction()
    assert.equal(a.statusCode, 201)
    assert.equal((await correction()).json().id, a.json().id)
    assert.equal((await submit('2000-01-01')).statusCode, 400)
    const results = await Promise.all([submit('2099-01-01'), submit('2099-01-01')])
    assert.deepEqual(results.map(r => r.statusCode).sort(), [201, 409])
    const current = await db.query('SELECT status,valid_until < current_date AS expired FROM partner_documents WHERE id=$1', [id])
    assert.deepEqual(current.rows[0], { status: 'verified', expired: true })
    const versions = await db.query("SELECT count(*)::int AS n FROM document_versions WHERE document_id=$1 AND status='in_review'", [id])
    assert.equal(versions.rows[0].n, 1)
    const versionId = results.find(r => r.statusCode === 201)!.json().id
    const review = (version: string, decision: string, role = 'ops') => app.inject({
      method: 'POST', url: '/v1/admin/document-versions/' + version + '/review',
      headers: { 'x-test-role': role }, payload: { decision, reason: 'Image unclear' },
    })
    assert.equal((await review(versionId, 'rejected', 'support')).statusCode, 403)
    assert.equal((await review(versionId, 'rejected')).statusCode, 200)
    const newKey = `partners/${pid}/documents/driving_licence/single-${randomUUID()}.jpg`
    const retry = await app.inject({ method: 'POST', url: '/v1/documents/driving_licence/submit',
      headers, payload: { s3Keys: [newKey], validUntil: '2099-01-01' } })
    assert.equal(retry.statusCode, 201)
    assert.equal((await review(retry.json().id, 'verified')).statusCode, 200)
    assert.equal((await review(retry.json().id, 'verified')).statusCode, 409)
    const history = await db.query('SELECT status,valid_until < current_date AS expired FROM document_versions WHERE document_id=$1', [id])
    assert.equal(history.rows.filter(r => r.status === 'rejected').length, 1)
    assert.equal(history.rows.filter(r => r.status === 'verified' && r.expired).length, 1)
    // An unrelated document rejection must not downgrade an already verified partner.
    await db.query("UPDATE partners SET kyc_status='verified' WHERE id=$1", [pid])
    const optional = await db.query("INSERT INTO partner_documents(partner_id,type,status) VALUES ($1,'pucc','in_review') RETURNING id", [pid])
    const rejected = await app.inject({ method: 'POST', url: '/v1/admin/documents/' + optional.rows[0].id + '/review',
      payload: { decision: 'rejected', reason: 'Image unclear' } })
    assert.equal(rejected.statusCode, 200)
    assert.equal(rejected.json().partnerKycStatus, 'verified')
    assert.equal((await db.query('SELECT kyc_status FROM partners WHERE id=$1', [pid])).rows[0].kyc_status, 'verified')

    // Order ownership and state remain authoritative after KYC and expiry change.
    const oid = randomUUID()
    const hash = createHash('sha256').update(oid + ':1234').digest('hex')
    await db.query(`INSERT INTO orders(id,order_code,hub_id,partner_id,status,customer_name,customer_phone,
      drop_address,drop_lat,drop_lng,delivery_code_hash,distance_km)
      SELECT $1,$2,id,$3,'assigned','Test','0000000000','Test',0,0,$4,1 FROM hubs LIMIT 1`,
      [oid, 'TEST-' + oid, pid, hash])
    await db.query("INSERT INTO order_crates(order_id,position,label,weight_grams,qr_code) VALUES ($1,1,'Test',100,$2)", [oid, oid])
    const action = (path: string, payload: object = {}) => app.inject({ method: 'POST', url: '/v1/orders/' + oid + '/' + path, headers, payload })
    assert.equal((await action('accept')).statusCode, 200)
    assert.equal((await action('crates/scan', { qrCode: oid })).statusCode, 200)
    assert.equal((await action('pickup')).statusCode, 200)
    await db.query("UPDATE partners SET kyc_status='in_review',is_online=false WHERE id=$1", [pid])
    await db.query("UPDATE partner_documents SET valid_until=current_date-1 WHERE id=$1", [id])
    assert.equal((await app.inject({ method: 'GET', url: '/v1/orders?tab=active', headers })).json().some((o: {id:string}) => o.id === oid), true)
    assert.equal((await action('arrive')).statusCode, 200)
    assert.equal((await action('deliver', { code: '1234' })).statusCode, 200)

  } finally {
    await app.close()
    await pool?.end()
    await db.end()
    await new Promise<void>((resolve, reject) => server.close(err => err ? reject(err) : resolve()))
  }
})
