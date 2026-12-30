package com.salomat.health.notification;

import com.google.auth.oauth2.GoogleCredentials;
import com.google.firebase.FirebaseApp;
import com.google.firebase.FirebaseOptions;
import com.google.firebase.messaging.BatchResponse;
import com.google.firebase.messaging.FirebaseMessaging;
import com.google.firebase.messaging.FirebaseMessagingException;
import com.google.firebase.messaging.MessagingErrorCode;
import com.google.firebase.messaging.MulticastMessage;
import java.io.ByteArrayInputStream;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;

@Service
public class FirebasePushService {
    private static final Logger log = LoggerFactory.getLogger(FirebasePushService.class);
    private static final int MAX_TOKENS_PER_REQUEST = 500;

    private final PushDeviceRepository devices;
    private final FirebaseMessaging messaging;

    public FirebasePushService(PushDeviceRepository devices,
            @Value("${app.push.firebase-service-account-json:}") String serviceAccountJson) {
        this.devices = devices;
        this.messaging = createMessaging(serviceAccountJson);
        if (messaging == null) {
            log.warn("Remote push is disabled; FIREBASE_SERVICE_ACCOUNT_JSON is not configured");
        }
    }

    public void send(Notification notification) {
        send(notification, notification.getBody());
    }

    public void send(Notification notification, String body) {
        if (messaging == null) return;
        List<PushDevice> registrations = devices.findByUserId(notification.getUserId());
        for (int start = 0; start < registrations.size(); start += MAX_TOKENS_PER_REQUEST) {
            List<PushDevice> batch = registrations.subList(
                    start, Math.min(start + MAX_TOKENS_PER_REQUEST, registrations.size()));
            sendBatch(notification, batch, body);
        }
    }

    public boolean isConfigured() {
        return messaging != null;
    }

    private void sendBatch(Notification notification, List<PushDevice> batch, String body) {
        List<String> tokens = batch.stream().map(PushDevice::getToken).toList();
        body = body == null ? "" : body;
        MulticastMessage message = MulticastMessage.builder()
                .addAllTokens(tokens)
                .setNotification(com.google.firebase.messaging.Notification.builder()
                        .setTitle(notification.getTitle())
                        .setBody(body)
                        .build())
                .putAllData(Map.of(
                        "notificationId", notification.getId().toString(),
                        "type", notification.getType(),
                        "title", notification.getTitle(),
                        "body", body,
                        "route", "MESSAGE".equals(notification.getType()) ? "/messages" : "/notifications"))
                .build();
        try {
            BatchResponse response = messaging.sendEachForMulticast(message);
            List<PushDevice> stale = new ArrayList<>();
            for (int i = 0; i < response.getResponses().size(); i++) {
                var result = response.getResponses().get(i);
                if (result.isSuccessful()) continue;
                FirebaseMessagingException failure = result.getException();
                if (failure != null && (failure.getMessagingErrorCode() == MessagingErrorCode.UNREGISTERED
                        || failure.getMessagingErrorCode() == MessagingErrorCode.INVALID_ARGUMENT)) {
                    stale.add(batch.get(i));
                } else if (failure != null) {
                    log.warn("Push delivery failed for a notification ({})", failure.getMessagingErrorCode());
                }
            }
            if (!stale.isEmpty()) devices.deleteAll(stale);
        } catch (FirebaseMessagingException error) {
            log.warn("Push batch delivery failed ({})", error.getMessagingErrorCode());
        }
    }

    private FirebaseMessaging createMessaging(String serviceAccountJson) {
        if (serviceAccountJson == null || serviceAccountJson.isBlank()) return null;
        try {
            var input = new ByteArrayInputStream(serviceAccountJson.getBytes(StandardCharsets.UTF_8));
            FirebaseOptions options = FirebaseOptions.builder()
                    .setCredentials(GoogleCredentials.fromStream(input))
                    .build();
            String appName = "salomat-push";
            FirebaseApp app = FirebaseApp.getApps().stream()
                    .filter(existing -> existing.getName().equals(appName))
                    .findFirst()
                    .orElseGet(() -> FirebaseApp.initializeApp(options, appName));
            return FirebaseMessaging.getInstance(app);
        } catch (IOException error) {
            throw new IllegalStateException("FIREBASE_SERVICE_ACCOUNT_JSON is invalid", error);
        }
    }
}
