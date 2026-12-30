package com.vpnexues.partner.service;

import com.vpnexues.partner.common.ApiException;
import com.vpnexues.partner.common.Db;
import com.vpnexues.partner.common.Json;
import com.vpnexues.partner.security.CurrentUser;
import com.vpnexues.partner.web.dto.Dtos;
import org.springframework.stereotype.Service;

import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;

@Service
public class DocumentService {
    public static final Set<String> DOC_TYPES = Set.of("aadhaar", "pan", "driving_licence", "vehicle_rc",
            "vehicle_insurance", "pucc", "police_verification", "selfie");
    public static final List<String> REQUIRED_DOCS = List.of("aadhaar", "pan", "driving_licence",
            "vehicle_rc", "vehicle_insurance", "selfie");
    /** Bicycles have no registration, fuel or motor vehicle documents to verify. */
    public static final List<String> BICYCLE_REQUIRED_DOCS = List.of("aadhaar", "pan", "selfie");
    private static final Set<String> CONTENT_TYPES = Set.of("image/jpeg", "image/png", "application/pdf");
    private static final Set<String> SIDES = Set.of("front", "back", "single");
    private static final Set<String> VEHICLES = Set.of("motorbike", "scooter", "electric_scooter", "bicycle");
    private static final Set<String> FUELS = Set.of("petrol", "electric", "cng", "none");

    private final Db db;
    private final CurrentUser current;
    private final StorageService storage;

    public DocumentService(Db db, CurrentUser current, StorageService storage) {
        this.db = db;
        this.current = current;
        this.storage = storage;
    }

    public static List<String> requiredDocsForVehicle(Object vehicleType) {
        return vehicleType != null && "bicycle".equals(String.valueOf(vehicleType))
                ? BICYCLE_REQUIRED_DOCS : REQUIRED_DOCS;
    }

    private String partnerVehicleType(String pid) {
        Map<String, Object> row = db.one(
                "SELECT COALESCE(v.type, p.vehicle_type)::text AS vehicle_type FROM partners p " +
                        "LEFT JOIN vehicles v ON v.partner_id = p.id WHERE p.id = ?", pid);
        return row == null || row.get("vehicleType") == null ? null : String.valueOf(row.get("vehicleType"));
    }

    private static String mask(String n) {
        String s = n.replaceAll("\\s", "");
        String masked = "X".repeat(Math.max(0, s.length() - 4)) + s.substring(Math.max(0, s.length() - 4));
        return masked.replaceAll("(.{4})(?=.)", "$1 ");
    }

    public Map<String, Object> list() {
        String pid = current.partnerId();
        List<Map<String, Object>> docs = db.query(
                "SELECT id, type, status, number_masked, source, file_url, s3_keys, valid_until, rejection_reason, submitted_at, reviewed_at, " +
                        "(valid_until IS NOT NULL AND valid_until < current_date + 30) AS expiring_soon, " +
                        "(SELECT json_build_object('id',v.id,'status',v.status,'rejection_reason',v.rejection_reason,'valid_until',v.valid_until) FROM document_versions v WHERE v.document_id=partner_documents.id AND v.status IN ('in_review','rejected') ORDER BY v.submitted_at DESC LIMIT 1) AS renewal " +
                        "FROM partner_documents WHERE partner_id = ? ORDER BY type", pid);
        for (Map<String, Object> d : docs) {
            Object fileUrl = d.get("fileUrl");
            if ((fileUrl == null || String.valueOf(fileUrl).isBlank())) {
                String key = firstKey(d.get("s3Keys"));
                if (key != null) {
                    d.put("fileUrl", storage.fileUrl(key));
                }
            }
            // Do not expose internal storage keys to the client.
            d.remove("s3Keys");
        }
        long verified = docs.stream().filter(d -> "verified".equals(String.valueOf(d.get("status")))).count();
        Set<String> present = docs.stream().map(d -> String.valueOf(d.get("type"))).collect(Collectors.toSet());
        List<String> requiredDocs = requiredDocsForVehicle(partnerVehicleType(pid));
        List<String> missing = requiredDocs.stream().filter(t -> !present.contains(t)).toList();
        return Json.map(
                "documents", docs,
                "verifiedCount", verified,
                "requiredCount", requiredDocs.size(),
                "missing", missing,
                "requiredDocuments", requiredDocs);
    }

    public Map<String, Object> uploadUrl(String type, Dtos.UploadUrlBody b) {
        validateType(type);
        if (!CONTENT_TYPES.contains(b.contentType())) {
            throw ApiException.badRequest("INVALID_FILE_TYPE", "Upload a JPG, PNG or PDF");
        }
        String side = b.side() == null ? "single" : b.side();
        if (!SIDES.contains(side)) throw ApiException.badRequest("INVALID_SIDE", "Choose front, back or single");
        String ext = switch (b.contentType()) {
            case "image/jpeg" -> "jpg";
            case "image/png" -> "png";
            default -> "pdf";
        };
        String key = "partners/" + current.partnerId() + "/documents/" + type + "/" + side + "-" + UUID.randomUUID() + "." + ext;
        return storage.presignUpload(key, b.contentType());
    }

    public Map<String, Object> storeUpload(String key, byte[] bytes) {
        if (bytes == null || bytes.length == 0) throw ApiException.badRequest("EMPTY_FILE", "The uploaded file is empty");
        storage.store(current.partnerId(), key, bytes);
        return Json.map("ok", true);
    }

    public record FileResource(byte[] bytes, String contentType) {}

    public FileResource readFile(String key) {
        String pid = current.partnerId();
        String prefix = "partners/" + pid + "/documents/";
        if (key == null || !key.startsWith(prefix)) {
            throw ApiException.notFound("File");
        }
        return new FileResource(storage.read(key), storage.contentTypeForKey(key));
    }

    public Map<String, Object> submit(String type, Dtos.SubmitDoc b) {
        validateType(type);
        if (b.s3Keys() == null || b.s3Keys().isEmpty() || b.s3Keys().size() > 2) {
            throw ApiException.badRequest("FILES_REQUIRED", "Upload 1 or 2 files first");
        }
        String pid = current.partnerId();
        String prefix = "partners/" + pid + "/documents/" + type + "/";
        if (b.s3Keys().stream().anyMatch(k -> k == null
                || !(k.startsWith(prefix) || k.startsWith("https://res.cloudinary.com/") || k.startsWith("http://res.cloudinary.com/")))) {
            throw ApiException.badRequest("BAD_S3_KEY", "Upload the file with an upload URL first");
        }
        if (("aadhaar".equals(type) || "pan".equals(type)) && !Boolean.TRUE.equals(b.consent())) {
            throw ApiException.badRequest("CONSENT_REQUIRED", "Consent is required for e-KYC");
        }
        LocalDate validUntil = null;
        if (b.validUntil() != null && !b.validUntil().isBlank()) {
            try {
                validUntil = LocalDate.parse(b.validUntil());
            } catch (Exception e) {
                throw ApiException.badRequest("INVALID_DATE", "Use YYYY-MM-DD for the expiry date");
            }
        }
        String masked = b.number() == null || b.number().isBlank() ? null : mask(b.number());
        String keysLiteral = pgTextArray(b.s3Keys());
        String fileUrl = resolveSubmittedFileUrl(b.fileUrl(), b.s3Keys());
        LocalDate valid = validUntil;
        return db.inTx(() -> {
            db.one("SELECT id FROM partners WHERE id = ? FOR UPDATE", pid);
            Map<String, Object> existing = db.one("SELECT *, valid_until < current_date AS expired FROM partner_documents WHERE partner_id=? AND type=?::document_type FOR UPDATE", pid, type);
            if (existing != null && "in_review".equals(existing.get("status")))
                throw ApiException.conflict("REVIEW_PENDING", "This document is already in review");
            boolean renewal = existing != null && Set.of("verified", "expired").contains(String.valueOf(existing.get("status")));
            if (renewal && (!"driving_licence".equals(type) || !Boolean.TRUE.equals(existing.get("expired"))))
                throw ApiException.conflict("CORRECTION_REQUIRED", "Request a correction through support");
            if (renewal && (valid == null || !valid.isAfter(LocalDate.now())))
                throw ApiException.badRequest("INVALID_EXPIRY", "Enter a future licence expiry date");
            if (renewal && db.one("SELECT id FROM document_versions WHERE document_id=? AND status='in_review'", existing.get("id")) != null)
                throw ApiException.conflict("REVIEW_PENDING", "A renewal is already in review");
            if (new java.util.HashSet<>(b.s3Keys()).size() != b.s3Keys().size())
                throw ApiException.badRequest("BAD_S3_KEY", "Upload a new file");
            for (String key : b.s3Keys()) {
                if (!key.substring(prefix.length()).matches("(front|back|single)-[0-9a-f-]{36}\\.(jpg|png|pdf)"))
                    throw ApiException.badRequest("BAD_S3_KEY", "Upload a new file");
                storage.verify(key);
            }
            if (db.one("SELECT id FROM partner_documents WHERE s3_keys && ?::text[] UNION ALL SELECT id FROM document_versions WHERE s3_keys && ?::text[] LIMIT 1", keysLiteral, keysLiteral) != null)
                throw ApiException.conflict("FILE_ALREADY_SUBMITTED", "Upload a new file");
            if (renewal) {
                Map<String,Object> version = db.one("INSERT INTO document_versions(document_id,s3_keys,number_masked,valid_until,status) VALUES (?,?::text[],?,?, 'in_review') RETURNING id,status,valid_until,submitted_at", existing.get("id"), keysLiteral, masked, valid);
                db.update("INSERT INTO document_events(document_id,status,note) VALUES (?,'in_review','Licence renewal submitted')", existing.get("id"));
                db.update("INSERT INTO notifications (partner_id, category, title, body) VALUES (?, 'account', ?, ?)",
                        pid, "Document submitted", "Your " + type.replace('_', ' ') + " renewal is under review.");
                version.put("type", type);
                version.put("documentId", existing.get("id"));
                return version;
            }
            if (existing != null) db.update("INSERT INTO document_versions(document_id,s3_keys,number_masked,valid_until,status,rejection_reason,submitted_at,reviewed_at,reviewed_by) SELECT id,s3_keys,number_masked,valid_until,status,rejection_reason,coalesce(submitted_at,created_at),reviewed_at,reviewed_by FROM partner_documents WHERE id=?", existing.get("id"));
            Map<String, Object> d = db.one(
                    "INSERT INTO partner_documents (partner_id, type, status, number_masked, s3_keys, file_url, valid_until, submitted_at, rejection_reason) " +
                            "VALUES (?, ?::document_type, 'in_review', ?, ?::text[], ?, ?, now(), NULL) " +
                            "ON CONFLICT (partner_id, type) DO UPDATE SET status = 'in_review', number_masked = EXCLUDED.number_masked, " +
                            "s3_keys = EXCLUDED.s3_keys, file_url = EXCLUDED.file_url, valid_until = EXCLUDED.valid_until, submitted_at = now(), rejection_reason = NULL, reviewed_at = NULL " +
                            "RETURNING id, type, status, number_masked, file_url, valid_until, submitted_at",
                    pid, type, masked, keysLiteral, fileUrl, valid);
            db.update("INSERT INTO document_events (document_id, status) VALUES (?, 'in_review')", d.get("id"));
            db.update("UPDATE partners SET kyc_status = 'in_review' WHERE id = ? AND kyc_status = 'not_started'", pid);
            db.update("INSERT INTO notifications (partner_id, category, title, body) VALUES (?, 'account', ?, ?)",
                    pid, "Document submitted", "Your " + type.replace('_', ' ') + " is under review.");
            return d;
        });
    }

    public List<Map<String,Object>> files(String id) {
        Map<String,Object> d = db.one("SELECT s3_keys FROM partner_documents WHERE id::text=? AND partner_id=?", id,current.partnerId());
        if (d == null) throw ApiException.notFound("Document");
        @SuppressWarnings("unchecked") List<Object> keys = (List<Object>) d.get("s3Keys");
        return keys.stream().map(k -> {
            String key = k.toString();
            String mime = key.endsWith(".jpg") ? "image/jpeg" : key.endsWith(".png") ? "image/png" : "application/pdf";
            return Json.map("contentType", mime, "data", java.util.Base64.getEncoder().encodeToString(storage.read(key)));
        }).toList();
    }

    public Map<String,Object> correction(String id, String reason, String description) {
        if (reason == null || description == null || reason.trim().length() < 3 || reason.length() > 80 ||
                description.trim().length() < 3 || description.length() > 1000 ||
                (reason + " " + description).matches("(?is).*(\\d[\\d\\s-]{5,}\\d|\\b[A-Z]{5}\\d{4}[A-Z]\\b).*"))
            throw ApiException.badRequest("INVALID_REQUEST", "Enter a reason and description without document numbers");
        return db.inTx(() -> {
            String pid = current.partnerId();
            db.one("SELECT id FROM partners WHERE id=? FOR UPDATE", pid);
            if (db.one("SELECT id FROM partner_documents WHERE id::text=? AND partner_id=? AND status='verified' FOR UPDATE", id, pid) == null)
                throw ApiException.notFound("Verified document");
            Map<String,Object> t = db.one("SELECT id,status FROM support_tickets WHERE document_id=?::uuid AND status IN ('open','waiting_on_partner')", id);
            if (t != null) return t;
            t = db.one("INSERT INTO support_tickets(partner_id,document_id,topic) VALUES (?,?::uuid,'Document correction') RETURNING id,status", pid,id);
            db.update("INSERT INTO support_messages(ticket_id,sender,body) VALUES (?,'partner',?)", t.get("id"), reason.trim()+"\n"+description.trim());
            return t;
        });
    }

    public Map<String, Object> vehicle() {
        return db.one("SELECT * FROM vehicles WHERE partner_id = ?", current.partnerId());
    }

    public Map<String, Object> saveVehicle(Dtos.VehicleBody b) {
        if (!VEHICLES.contains(b.type())) throw ApiException.badRequest("INVALID_VEHICLE", "Choose a valid vehicle type");
        boolean bicycle = "bicycle".equals(b.type());
        String reg = b.registrationNumber() == null ? "" : b.registrationNumber().trim().toUpperCase();
        if (!bicycle && !reg.matches("^[A-Z]{2}\\s?\\d{1,2}\\s?[A-Z]{0,3}\\s?\\d{1,4}$")) {
            throw ApiException.badRequest("INVALID_REGISTRATION", "Enter a valid registration number");
        }
        String fuel = bicycle ? "none" : b.fuel();
        if (fuel != null && !FUELS.contains(fuel)) {
            throw ApiException.badRequest("INVALID_FUEL", "Choose a valid fuel type");
        }
        if (!bicycle && b.year() != null && (b.year() < 1990 || b.year() > 2100)) {
            throw ApiException.badRequest("INVALID_YEAR", "Enter a valid year");
        }
        return db.inTx(() -> {
            Map<String, Object> saved = db.one(
                    "INSERT INTO vehicles (partner_id, type, registration_number, make_model, year, colour, fuel) " +
                            "VALUES (?, ?::vehicle_type, ?, ?, ?, ?, ?) " +
                            "ON CONFLICT (partner_id) DO UPDATE SET type = EXCLUDED.type, registration_number = EXCLUDED.registration_number, " +
                            "make_model = EXCLUDED.make_model, year = EXCLUDED.year, colour = EXCLUDED.colour, fuel = EXCLUDED.fuel RETURNING *",
                    current.partnerId(), b.type(), bicycle ? "" : reg, bicycle ? null : b.makeModel(),
                    bicycle ? null : b.year(), b.colour(), fuel);
            db.update("UPDATE partners SET vehicle_type = ?::vehicle_type WHERE id = ?", b.type(), current.partnerId());
            return saved;
        });
    }

    private void validateType(String type) {
        if (!DOC_TYPES.contains(type)) throw ApiException.badRequest("INVALID_DOC_TYPE", "Unknown document type");
    }

    public static String pgTextArray(List<String> values) {
        return "{" + values.stream()
                .map(v -> "\"" + v.replace("\\", "\\\\").replace("\"", "\\\"") + "\"")
                .collect(Collectors.joining(",")) + "}";
    }

    private String resolveSubmittedFileUrl(String explicitFileUrl, List<String> keys) {
        if (explicitFileUrl != null && !explicitFileUrl.isBlank()) {
            String url = explicitFileUrl.trim();
            if (url.startsWith("https://res.cloudinary.com/") || url.startsWith("http://res.cloudinary.com/")) {
                return url;
            }
        }
        String first = keys == null || keys.isEmpty() ? null : keys.get(0);
        if (first == null) return null;
        if (first.startsWith("https://res.cloudinary.com/") || first.startsWith("http://res.cloudinary.com/")) {
            return first;
        }
        if (first.startsWith("partners/")) {
            return storage.fileUrl(first);
        }
        return null;
    }

    @SuppressWarnings("unchecked")
    private static String firstKey(Object raw) {
        if (raw == null) return null;
        if (raw instanceof List<?> list) {
            for (Object item : list) {
                if (item != null && !String.valueOf(item).isBlank()) return String.valueOf(item);
            }
            return null;
        }
        if (raw instanceof Object[] arr) {
            for (Object item : arr) {
                if (item != null && !String.valueOf(item).isBlank()) return String.valueOf(item);
            }
            return null;
        }
        String s = String.valueOf(raw).trim();
        return s.isEmpty() ? null : s;
    }
}
