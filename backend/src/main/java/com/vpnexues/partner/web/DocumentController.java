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

    @GetMapping("/documents/{id}")
    public Map<String, Object> get(@PathVariable String id) {
        return service.get(id);
    }

    @DeleteMapping("/documents/{id}")
    public Map<String, Object> delete(@PathVariable String id) {
        return service.delete(id);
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

    @GetMapping("/vehicle")
    public Map<String, Object> vehicle() {
        return service.vehicle();
    }

    @PutMapping("/vehicle")
    public Map<String, Object> saveVehicle(@Valid @RequestBody Dtos.VehicleBody body) {
        return service.saveVehicle(body);
    }
}
