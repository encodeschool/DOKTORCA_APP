package com.salomat.health.catalog;

import java.time.OffsetDateTime;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.web.server.ResponseStatusException;

@Service
public class OsonAptekaCatalogService {
    private final OsonAptekaClient client;
    private final PharmacyCatalogRepository repository;

    public OsonAptekaCatalogService(OsonAptekaClient client, PharmacyCatalogRepository repository) {
        this.client = client;
        this.repository = repository;
    }

    public boolean hasAuthorizedAccess() {
        return client.hasAuthorizedAccess();
    }

    public SyncCounts syncSearch(String query, int limit, Double latitude, Double longitude) {
        if (!client.hasAuthorizedAccess() || query.length() < 3) {
            return new SyncCounts(0, 0);
        }
        try {
            List<OsonAptekaParser.ProductRef> products = client.searchProducts(query, limit);
            return saveProductsAndOffers(products, limit, latitude, longitude);
        } catch (OsonAptekaClient.AuthorizationException exception) {
            throw new ResponseStatusException(HttpStatus.BAD_GATEWAY, exception.getMessage(), exception);
        }
    }

    public SyncCounts syncProducts(
            List<OsonAptekaParser.ProductRef> products,
            int offerLimit,
            Double latitude,
            Double longitude) {
        try {
            return saveProductsAndOffers(products, offerLimit, latitude, longitude);
        } catch (OsonAptekaClient.AuthorizationException exception) {
            throw new IllegalStateException(exception.getMessage(), exception);
        }
    }

    private SyncCounts saveProductsAndOffers(
            List<OsonAptekaParser.ProductRef> products,
            int offerLimit,
            Double latitude,
            Double longitude) {
        boolean browseAuthorized = !products.isEmpty() && client.hasAuthorizedAccess();
        OffsetDateTime browseStartedAt = browseAuthorized ? OffsetDateTime.now() : null;
        List<OsonAptekaClient.ProductOffer> offers = browseAuthorized
                ? client.browseProductOffers(products, offerLimit, latitude, longitude) : List.of();
        Map<String, Long> productIds = new HashMap<>();
        for (OsonAptekaParser.ProductRef product : products) {
            long productId = repository.saveProduct(new OsonAptekaParser.ProductPage(
                    product.sourceId(),
                    product.name(),
                    product.manufacturer(),
                    product.imageUrl(),
                    product.referencePrice(),
                    product.url(),
                    List.of()));
            productIds.put(product.sourceId(), productId);
        }

        int offersSaved = 0;
        for (OsonAptekaClient.ProductOffer productOffer : offers) {
            Long productId = productIds.get(productOffer.sourceProductId());
            if (productId == null) {
                continue;
            }
            OsonAptekaParser.Offer offer = productOffer.offer();
            long pharmacyId = repository.savePharmacy(offer);
            repository.saveOffer(productId, pharmacyId, offer.price(), offer.sourceUrl(),
                    offer.sourceSyncedAt());
            offersSaved++;
        }
        if (browseStartedAt != null) {
            productIds.values().forEach(productId ->
                    repository.expireOffersForProduct(productId, browseStartedAt));
        }
        return new SyncCounts(products.size(), offersSaved);
    }

    public record SyncCounts(int productsSeen, int offersSeen) {}
}
