package com.salomat.health.catalog;

import java.net.http.HttpClient;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.List;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.client.JdkClientHttpRequestFactory;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;
import org.springframework.web.client.RestClient;

@Component
public class PharmacyCatalogSyncJob {
    private static final Logger log = LoggerFactory.getLogger(PharmacyCatalogSyncJob.class);
    private static final String POPULAR_PRODUCTS_URL = "https://osonapteka.uz/popular-products";

    private final OsonAptekaParser parser;
    private final PharmacyCatalogRepository repository;
    private final RestClient http;
    private final boolean enabled;
    private final int maxProducts;
    private final long delayMillis;

    public PharmacyCatalogSyncJob(
            OsonAptekaParser parser,
            PharmacyCatalogRepository repository,
            @Value("${app.pharmacy-catalog.oson.enabled:false}") boolean enabled,
            @Value("${app.pharmacy-catalog.oson.max-products:20}") int maxProducts,
            @Value("${app.pharmacy-catalog.oson.delay-millis:1000}") long delayMillis,
            @Value("${app.pharmacy-catalog.user-agent:SalomatHealthCatalog/0.1}") String userAgent) {
        this.parser = parser;
        this.repository = repository;
        this.enabled = enabled;
        this.maxProducts = Math.max(1, Math.min(maxProducts, 100));
        this.delayMillis = Math.max(0, delayMillis);

        HttpClient client = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(5)).build();
        JdkClientHttpRequestFactory requestFactory = new JdkClientHttpRequestFactory(client);
        requestFactory.setReadTimeout(Duration.ofSeconds(20));
        this.http = RestClient.builder()
                .requestFactory(requestFactory)
                .defaultHeader("User-Agent", userAgent)
                .build();
    }

    @Scheduled(
            fixedDelayString = "${app.pharmacy-catalog.sync-interval:PT6H}",
            initialDelayString = "${app.pharmacy-catalog.initial-delay:PT30S}")
    public void sync() {
        if (!enabled) {
            return;
        }

        repository.startSync();
        int productsSeen = 0;
        int offersSeen = 0;
        try {
            String listingHtml = fetch(POPULAR_PRODUCTS_URL);
            List<OsonAptekaParser.ProductRef> productRefs =
                    parser.parsePopularProducts(listingHtml).stream().limit(maxProducts).toList();
            if (productRefs.isEmpty()) {
                throw new IllegalStateException("Oson Apteka popular-products page contained no product links");
            }

            int productsAttempted = 0;
            for (OsonAptekaParser.ProductRef ref : productRefs) {
                if (productsAttempted > 0) {
                    pause();
                }
                productsAttempted++;
                OsonAptekaParser.ProductPage product =
                        parser.parseProductPage(ref.sourceId(), ref.url(), fetch(ref.url()));
                if (product.offers().isEmpty()) {
                    log.warn("Skipping Oson Apteka product {} because it has no published pharmacy offers",
                            ref.sourceId());
                    continue;
                }

                long productId = repository.saveProduct(product);
                productsSeen++;
                for (OsonAptekaParser.Offer offer : product.offers()) {
                    long pharmacyId = repository.savePharmacy(offer);
                    repository.saveOffer(productId, pharmacyId, offer.price(), offer.sourceUrl());
                    offersSeen++;
                }
            }
            repository.completeSync(productsSeen, offersSeen);
            log.info("Oson Apteka catalog sync completed: {} products, {} offers", productsSeen, offersSeen);
        } catch (RuntimeException | InterruptedException exception) {
            if (exception instanceof InterruptedException) {
                Thread.currentThread().interrupt();
            }
            String message = exception.getMessage() == null ? exception.getClass().getSimpleName() : exception.getMessage();
            repository.failSync(productsSeen, offersSeen, message);
            log.error("Oson Apteka catalog sync failed after {} products and {} offers: {}",
                    productsSeen, offersSeen, message, exception);
        }
    }

    private String fetch(String url) {
        byte[] response = http.get().uri(url).retrieve().body(byte[].class);
        if (response == null || response.length == 0) {
            throw new IllegalStateException("Oson Apteka returned an empty page: " + url);
        }
        return new String(response, StandardCharsets.UTF_8);
    }

    private void pause() throws InterruptedException {
        if (delayMillis > 0) {
            Thread.sleep(delayMillis);
        }
    }
}
