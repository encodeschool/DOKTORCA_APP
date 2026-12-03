package com.salomat.health.review;

import com.salomat.health.review.ReviewService.CreateRequest;
import java.security.Principal;
import java.util.List;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1")
public class ReviewController {
    private final ReviewService service;

    public ReviewController(ReviewService service) { this.service = service; }

    @PostMapping("/reviews")
    @ResponseStatus(HttpStatus.CREATED)
    public Review create(Principal me, @RequestBody CreateRequest req) { return service.create(me.getName(), req); }

    @GetMapping("/doctors/{id}/reviews")
    public List<Review> forDoctor(@PathVariable Long id) { return service.forDoctor(id); }
}
