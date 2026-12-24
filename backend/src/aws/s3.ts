import { GetObjectCommand, PutObjectCommand, S3Client } from '@aws-sdk/client-s3'
import { getSignedUrl } from '@aws-sdk/s3-request-presigner'
import { config } from '../config.js'
import { AppError } from '../lib/errors.js'

// Credentials: default provider chain (ECS task role / App Runner instance role / local ~/.aws profile).
// S3_ENDPOINT switches to an S3-compatible store (e.g. Supabase Storage) for non-AWS hosting.
const s3 = new S3Client({
  region: config.AWS_REGION,
  ...(config.S3_ENDPOINT ? { endpoint: config.S3_ENDPOINT, forcePathStyle: config.S3_FORCE_PATH_STYLE } : {}),
})
const sse = config.S3_SSE === 'none' ? undefined : config.S3_SSE

function bucket() {
  if (!config.S3_DOCUMENTS_BUCKET) throw new AppError(503, 'STORAGE_NOT_CONFIGURED', 'Document storage is not configured yet (set S3_DOCUMENTS_BUCKET).')
  return config.S3_DOCUMENTS_BUCKET
}

export const ALLOWED_UPLOAD_TYPES = { 'image/jpeg': 'jpg', 'image/png': 'png', 'application/pdf': 'pdf' } as const
export type UploadContentType = keyof typeof ALLOWED_UPLOAD_TYPES

/**
 * The app uploads files straight to S3 with a short-lived presigned PUT URL,
 * so large images never pass through the API container.
 */
export async function presignUpload(key: string, contentType: UploadContentType) {
  const url = await getSignedUrl(
    s3,
    new PutObjectCommand({ Bucket: bucket(), Key: key, ContentType: contentType, IfNoneMatch: '*', ServerSideEncryption: sse }),
    { expiresIn: config.S3_UPLOAD_URL_TTL_SECONDS },
  )
  return { url, method: 'PUT' as const, headers: { 'Content-Type': contentType, 'If-None-Match': '*', ...(sse ? { 'x-amz-server-side-encryption': sse } : {}) }, key, expiresIn: config.S3_UPLOAD_URL_TTL_SECONDS }
}

export async function presignDownload(key: string, expiresIn = 120) {
  return getSignedUrl(s3, new GetObjectCommand({ Bucket: bucket(), Key: key }), { expiresIn })
}

/** Verify the stored object rather than accepting a client-provided URL. */
export async function verifyUpload(key: string) {
  const { HeadObjectCommand } = await import('@aws-sdk/client-s3')
  try {
    const object = await s3.send(new HeadObjectCommand({ Bucket: bucket(), Key: key }))
    const expected = key.endsWith('.jpg') ? 'image/jpeg' : key.endsWith('.png') ? 'image/png' : key.endsWith('.pdf') ? 'application/pdf' : ''
    if (!expected || object.ContentType !== expected || !object.ContentLength || object.ContentLength > 10 * 1024 * 1024) throw new Error('invalid')
    const prefix = await s3.send(new GetObjectCommand({ Bucket: bucket(), Key: key, Range: 'bytes=0-7' }))
    const bytes = Buffer.from(await prefix.Body!.transformToByteArray())
    const signature = expected === 'image/jpeg' ? 'ffd8ff' : expected === 'image/png' ? '89504e470d0a1a0a' : '255044462d'
    if (!bytes.toString('hex').startsWith(signature)) throw new Error('invalid')
  } catch {
    throw new AppError(400, 'INVALID_UPLOAD', 'Upload a supported file before submitting')
  }
}

export async function readUpload(key: string) {
  const object = await s3.send(new GetObjectCommand({ Bucket: bucket(), Key: key }))
  return { contentType: object.ContentType, data: Buffer.from(await object.Body!.transformToByteArray()).toString('base64') }
}
