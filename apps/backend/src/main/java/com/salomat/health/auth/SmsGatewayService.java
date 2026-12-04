package com.salomat.health.auth;

import com.salomat.health.auth.SmsGatewayDtos.SmsJob;
import com.salomat.health.common.BusinessException;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.time.Duration;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.data.domain.PageRequest;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class SmsGatewayService {
    private static final int MAX_DELIVERY_ATTEMPTS = 3;
    private static final Duration MESSAGE_TTL = Duration.ofMinutes(10);
    private final SmsGatewayJobRepository jobs;
    private final String gatewayToken;

    public SmsGatewayService(
            SmsGatewayJobRepository jobs,
            @Value("${app.sms.gateway-token:}") String gatewayToken) {
        this.jobs = jobs;
        this.gatewayToken = gatewayToken == null ? "" : gatewayToken.trim();
    }

    public void requireConfigured() {
        if (gatewayToken.length() < 32) {
            throw new BusinessException(HttpStatus.SERVICE_UNAVAILABLE, "SMS_GATEWAY_NOT_CONFIGURED",
                    "SMS verification is not configured on this server.");
        }
    }

    public void authorize(String providedToken) {
        requireConfigured();
        if (providedToken == null || !MessageDigest.isEqual(
                gatewayToken.getBytes(StandardCharsets.UTF_8),
                providedToken.getBytes(StandardCharsets.UTF_8))) {
            throw new BusinessException(HttpStatus.UNAUTHORIZED, "SMS_GATEWAY_UNAUTHORIZED",
                    "SMS gateway authentication failed.");
        }
    }

    @Transactional
    public void enqueue(String phoneNumber, String message) {
        requireConfigured();
        SmsGatewayJob job = new SmsGatewayJob();
        job.setPhoneNumber(phoneNumber);
        job.setMessage(message);
        jobs.save(job);
    }

    @Transactional
    public SmsJob claimNext() {
        Instant now = Instant.now();
        jobs.deleteByCreatedAtBeforeAndStatus(
                now.minus(Duration.ofDays(7)), SmsGatewayJob.Status.FAILED);
        jobs.deleteByCreatedAtBeforeAndStatus(
                now.minus(MESSAGE_TTL), SmsGatewayJob.Status.QUEUED);
        List<SmsGatewayJob> available =
                jobs.findClaimable(now, now.minusSeconds(90), PageRequest.of(0, 1));
        if (available.isEmpty()) return null;

        SmsGatewayJob job = available.get(0);
        if (job.getCreatedAt().isBefore(now.minus(MESSAGE_TTL))) {
            job.setStatus(SmsGatewayJob.Status.FAILED);
            job.setClaimedAt(null);
            job.setMessage("");
            jobs.save(job);
            return null;
        }
        if (job.getStatus() == SmsGatewayJob.Status.CLAIMED) {
            int attempts = job.getAttempts() + 1;
            job.setAttempts(attempts);
            if (attempts >= MAX_DELIVERY_ATTEMPTS) {
                job.setStatus(SmsGatewayJob.Status.FAILED);
                job.setClaimedAt(null);
                job.setMessage("");
                jobs.save(job);
                return null;
            }
        }
        job.setStatus(SmsGatewayJob.Status.CLAIMED);
        job.setClaimedAt(now);
        jobs.save(job);
        return new SmsJob(job.getId(), job.getPhoneNumber(), job.getMessage());
    }

    @Transactional
    public void recordResult(UUID jobId, boolean accepted) {
        SmsGatewayJob job = jobs.findByIdForUpdate(jobId)
                .orElseThrow(() -> new BusinessException(HttpStatus.NOT_FOUND,
                        "SMS_JOB_NOT_FOUND", "SMS job was not found."));
        if (job.getStatus() != SmsGatewayJob.Status.CLAIMED) {
            throw new BusinessException(HttpStatus.CONFLICT, "SMS_JOB_NOT_CLAIMED",
                    "SMS job is no longer active.");
        }
        if (accepted) {
            jobs.delete(job);
            return;
        }

        int attempts = job.getAttempts() + 1;
        job.setAttempts(attempts);
        job.setClaimedAt(null);
        if (attempts >= MAX_DELIVERY_ATTEMPTS) {
            job.setStatus(SmsGatewayJob.Status.FAILED);
            job.setMessage("");
        } else {
            job.setStatus(SmsGatewayJob.Status.QUEUED);
            job.setAvailableAt(Instant.now().plusSeconds(30L * attempts));
        }
        jobs.save(job);
    }
}
