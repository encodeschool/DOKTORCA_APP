package com.salomat.health.realtime;

import static org.junit.jupiter.api.Assertions.assertDoesNotThrow;
import static org.junit.jupiter.api.Assertions.assertEquals;

import java.io.IOException;
import java.util.UUID;
import java.util.concurrent.atomic.AtomicInteger;
import org.junit.jupiter.api.Test;
import org.springframework.web.servlet.mvc.method.annotation.SseEmitter;

class RealtimeEventHubTest {
    @Test
    void disconnectedSubscriberDoesNotFailEventPublishOrRemainRegistered() {
        var sends = new AtomicInteger();
        RealtimeEventHub hub = new RealtimeEventHub() {
            @Override
            protected SseEmitter createEmitter() {
                return new SseEmitter(0L) {
                    @Override
                    public void send(SseEventBuilder builder) throws IOException {
                        if (sends.incrementAndGet() > 1) throw new IOException("client disconnected");
                    }
                };
            }
        };
        UUID userId = UUID.randomUUID();
        hub.subscribe(userId);

        assertDoesNotThrow(() -> hub.publish(userId, "message", "{}"));
        assertDoesNotThrow(() -> hub.publish(userId, "message", "{}"));
        assertEquals(2, sends.get());
    }
}
