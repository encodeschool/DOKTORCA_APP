package com.salomat.health.auth;

import com.salomat.health.auth.SmsGatewayDtos.SmsJob;
import com.salomat.health.auth.SmsGatewayDtos.SmsJobResult;
import jakarta.validation.Valid;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1/sms-gateway/jobs")
public class SmsGatewayController {
    private final SmsGatewayService gateway;

    public SmsGatewayController(SmsGatewayService gateway) {
        this.gateway = gateway;
    }

    @PostMapping("/claim")
    public ResponseEntity<SmsJob> claim(
            @RequestHeader(value = "X-SMS-Gateway-Token", required = false) String token) {
        gateway.authorize(token);
        SmsJob job = gateway.claimNext();
        return job == null ? ResponseEntity.noContent().build() : ResponseEntity.ok(job);
    }

    @PostMapping("/{jobId}/result")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void result(
            @RequestHeader(value = "X-SMS-Gateway-Token", required = false) String token,
            @PathVariable UUID jobId,
            @Valid @RequestBody SmsJobResult result) {
        gateway.authorize(token);
        gateway.recordResult(jobId, result.accepted());
    }
}
