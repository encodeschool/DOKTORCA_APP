package com.salomat.health.timeline;

import java.time.Instant;
import java.util.List;
import java.util.UUID;
import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Service;

@Service
public class TimelineService {
    private static final int PAGE_SIZE = 50;
    private final TimelineRepository repository;

    public TimelineService(TimelineRepository repository) { this.repository = repository; }

    /** Other modules call this so every medical event ends up on the timeline. */
    public void record(UUID ownerId, UUID memberId, String type, String title, String details, Instant at) {
        TimelineEvent e = new TimelineEvent();
        e.setOwnerId(ownerId);
        e.setMemberId(memberId);
        e.setType(type);
        e.setTitle(title);
        e.setDetails(details);
        e.setOccurredAt(at);
        repository.save(e);
    }

    public List<TimelineEvent> list(UUID ownerId, UUID memberId, int page) {
        var paging = PageRequest.of(page, PAGE_SIZE);
        return memberId == null ? repository.findByOwnerIdOrderByOccurredAtDesc(ownerId, paging)
                : repository.findByOwnerIdAndMemberIdOrderByOccurredAtDesc(ownerId, memberId, paging);
    }
}
