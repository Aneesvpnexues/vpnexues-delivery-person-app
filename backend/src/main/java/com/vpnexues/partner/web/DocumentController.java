package com.vpnexues.partner.web;

import com.vpnexues.partner.service.DocumentService;
import com.vpnexues.partner.web.dto.Dtos;
import jakarta.validation.Valid;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.Map;

@RestController
@RequestMapping("/v1")
public class DocumentController {
    private final DocumentService service;

    public DocumentController(DocumentService service) {
        this.service = service;
    }

    @GetMapping("/documents")
    public Map<String, Object> list() {
        return service.list();
    }

    @PostMapping("/documents/{type}/upload-url")
    public Map<String, Object> uploadUrl(@PathVariable String type, @Valid @RequestBody Dtos.UploadUrlBody body) {
        return service.uploadUrl(type, body);
    }

    @PutMapping("/documents/upload")
    public Map<String, Object> upload(@RequestParam String key, @RequestBody byte[] body) {
        return service.storeUpload(key, body);
    }

    @GetMapping("/documents/file")
    public ResponseEntity<byte[]> file(@RequestParam String key) {
        DocumentService.FileResource file = service.readFile(key);
        return ResponseEntity.ok()
                .header("Content-Type", file.contentType())
                .body(file.bytes());
    }

    @PostMapping("/documents/{type}/submit")
    public ResponseEntity<Map<String, Object>> submit(@PathVariable String type, @Valid @RequestBody Dtos.SubmitDoc body) {
        return ResponseEntity.status(201).body(service.submit(type, body));
    }

    @GetMapping("/documents/{id}/files")
    public java.util.List<Map<String,Object>> files(@PathVariable String id) {
        return service.files(id);
    }

    @DeleteMapping("/documents/{id}")
    public void delete(@PathVariable String id) {
        throw com.vpnexues.partner.common.ApiException.conflict("DOCUMENT_IMMUTABLE", "Submitted documents cannot be deleted");
    }

    public record Correction(String reason, String description) {}
    @PostMapping("/documents/{id}/correction")
    public Map<String,Object> correction(@PathVariable String id, @RequestBody Correction body) {
        return service.correction(id, body.reason(), body.description());
    }

    @GetMapping("/vehicle")
    public Map<String, Object> vehicle() {
        return service.vehicle();
    }

    @PutMapping("/vehicle")
    public Map<String, Object> saveVehicle(@Valid @RequestBody Dtos.VehicleBody body) {
        return service.saveVehicle(body);
    }
}
