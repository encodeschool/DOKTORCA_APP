package com.salomat.health.catalog;

import com.fasterxml.jackson.databind.JsonNode;
import java.math.BigDecimal;
import java.net.http.HttpClient;
import java.time.Duration;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.OffsetDateTime;
import java.time.ZoneId;
import java.time.ZoneOffset;
import java.time.format.DateTimeParseException;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.http.client.JdkClientHttpRequestFactory;
import org.springframework.stereotype.Component;
import org.springframework.web.client.RestClient;
import org.springframework.web.client.RestClientResponseException;

@Component
public class OsonAptekaClient {
    private static final String ORIGIN = "https://osonapteka.uz";
    private static final String PRODUCT_SEARCH_URL = ORIGIN + "/api/web/Product/Search";
    private static final String PRODUCT_BROWSE_URL = ORIGIN + "/_browse/product-list";
    private static final int ALL_UZBEKISTAN_REGION_ID = 21;
    private static final ZoneId OSON_ZONE = ZoneId.of("Asia/Tashkent");

    private final RestClient http;
    private final boolean authorized;

    public OsonAptekaClient(
            @Value("${app.pharmacy-catalog.oson.authorization-header:}") String authorizationHeader,
            @Value("${app.pharmacy-catalog.oson.cookie-header:}") String cookieHeader,
            @Value("${app.pharmacy-catalog.user-agent:SalomatHealthCatalog/0.1}") String userAgent) {
        this.authorized = !authorizationHeader.isBlank() || !cookieHeader.isBlank();

        HttpClient client = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(5)).build();
        JdkClientHttpRequestFactory requestFactory = new JdkClientHttpRequestFactory(client);
        requestFactory.setReadTimeout(Duration.ofSeconds(20));
        RestClient.Builder builder = RestClient.builder()
                .requestFactory(requestFactory)
                .defaultHeader(HttpHeaders.USER_AGENT, userAgent)
                .defaultHeader(HttpHeaders.ORIGIN, ORIGIN)
                .defaultHeader(HttpHeaders.REFERER, ORIGIN + "/");
        if (!authorizationHeader.isBlank()) {
            builder.defaultHeader(HttpHeaders.AUTHORIZATION, authorizationHeader);
        }
        if (!cookieHeader.isBlank()) {
            builder.defaultHeader(HttpHeaders.COOKIE, cookieHeader);
        }
        this.http = builder.build();
    }

    public boolean hasAuthorizedAccess() {
        return authorized;
    }

    public List<OsonAptekaParser.ProductRef> searchProducts(String query, int limit) {
        Map<String, Object> payload = Map.of(
                "pageSize", Math.min(Math.max(limit, 1), 50),
                "page", 1,
                "searchText", query,
                "showOnlyExistInStore", true,
                "regionList", List.of(ALL_UZBEKISTAN_REGION_ID));
        return parseProductSearchResponse(post(PRODUCT_SEARCH_URL, payload));
    }

    public List<ProductOffer> browseProductOffers(
            List<OsonAptekaParser.ProductRef> products,
            int limit,
            Double latitude,
            Double longitude) {
        if (products.isEmpty()) {
            return List.of();
        }

        Map<String, OsonAptekaParser.ProductRef> productsBySlug = new HashMap<>();
        List<Map<String, Object>> requestedProducts = new ArrayList<>();
        for (OsonAptekaParser.ProductRef product : products) {
            productsBySlug.put(product.sourceId(), product);
            requestedProducts.add(Map.of("slug", product.sourceId(), "quantity", 0));
        }
        int pageSize = Math.min(Math.max(limit, 1), 100);
        Map<String, Object> payload = new LinkedHashMap<>();
        payload.put("productList", requestedProducts);
        payload.put("regionList", List.of(ALL_UZBEKISTAN_REGION_ID));
        payload.put("language", "ru");
        payload.put("maxUpdateHour", 168);
        payload.put("sortBy", "total");
        payload.put("isOnline", true);
        payload.put("hasCashBack", false);
        payload.put("hasDelivery", false);
        payload.put("pageSize", pageSize);
        payload.put("page", 1);
        payload.put("latitude", latitude);
        payload.put("longitude", longitude);
        payload.put("maxDistance", null);

        JsonNode firstPage = post(PRODUCT_BROWSE_URL, payload);
        List<ProductOffer> offers = new ArrayList<>(parseBrowseResponse(firstPage, productsBySlug));
        int totalCount = firstPage.path("data").path("totalCount").asInt(offers.size());
        int pages = Math.min((int) Math.ceil((double) Math.min(totalCount, limit) / pageSize), 10);
        for (int page = 2; page <= pages; page++) {
            payload.put("page", page);
            offers.addAll(parseBrowseResponse(post(PRODUCT_BROWSE_URL, payload), productsBySlug));
        }
        return List.copyOf(offers.subList(0, Math.min(offers.size(), limit)));
    }

    List<OsonAptekaParser.ProductRef> parseProductSearchResponse(JsonNode response) {
        JsonNode items = requireItems(response, "Oson Apteka product search");
        List<OsonAptekaParser.ProductRef> products = new ArrayList<>();
        for (JsonNode item : items) {
            String slug = text(item, "slug");
            if (slug == null) {
                continue;
            }
            String name = firstText(item, "productName", "productFullName");
            BigDecimal referencePrice = decimal(item.path("minPrice"));
            products.add(new OsonAptekaParser.ProductRef(
                    slug,
                    name == null ? slug : name,
                    firstText(item, "manufacturerName", "brandName"),
                    text(item, "imageURI"),
                    referencePrice,
                    productUrl(slug)));
        }
        return List.copyOf(products);
    }

    List<ProductOffer> parseBrowseResponse(
            JsonNode response,
            Map<String, OsonAptekaParser.ProductRef> productsBySlug) {
        JsonNode items = requireItems(response, "Oson Apteka pharmacy browse");
        List<ProductOffer> offers = new ArrayList<>();
        for (JsonNode pharmacy : items) {
            if (!pharmacy.path("isOnline").asBoolean(true)) {
                continue;
            }
            String pharmacySlug = text(pharmacy, "slug");
            String pharmacyName = text(pharmacy, "name");
            if (pharmacySlug == null || pharmacyName == null) {
                continue;
            }
            OffsetDateTime sourceSyncedAt = parseSourceTime(text(pharmacy, "syncedTime"));
            String city = joinNonBlank(text(pharmacy, "parentRegionName"), text(pharmacy, "regionName"));
            String pharmacyUrl = ORIGIN + "/pos/" + pharmacySlug;
            String openingHours = openingHours(pharmacy);
            JsonNode pharmacyProducts = pharmacy.path("productList");
            if (!pharmacyProducts.isArray()) {
                continue;
            }
            for (JsonNode pharmacyProduct : pharmacyProducts) {
                String productSlug = text(pharmacyProduct, "slug");
                OsonAptekaParser.ProductRef product = productsBySlug.get(productSlug);
                BigDecimal price = decimal(pharmacyProduct.path("price"));
                if (product == null) {
                    continue;
                }
                if (price == null) {
                    throw new IllegalStateException("Oson Apteka returned a pharmacy offer without a numeric price");
                }
                if (isExpired(text(pharmacyProduct, "expirationDate"))) {
                    continue;
                }
                OsonAptekaParser.Offer offer = new OsonAptekaParser.Offer(
                        pharmacySlug,
                        pharmacyName,
                        text(pharmacy, "address"),
                        city,
                        text(pharmacy, "landmark"),
                        openingHours,
                        text(pharmacy, "imageURI"),
                        pharmacyUrl,
                        price,
                        product.url(),
                        sourceSyncedAt);
                offers.add(new ProductOffer(productSlug, offer));
            }
        }
        return List.copyOf(offers);
    }

    private JsonNode post(String url, Object payload) {
        try {
            JsonNode response = http.post()
                    .uri(url)
                    .contentType(MediaType.APPLICATION_JSON)
                    .body(payload)
                    .retrieve()
                    .body(JsonNode.class);
            if (response == null) {
                throw new IllegalStateException("Oson Apteka returned an empty response");
            }
            return response;
        } catch (RestClientResponseException exception) {
            if (exception.getStatusCode().value() == 401 || exception.getStatusCode().value() == 403) {
                throw new AuthorizationException(
                        "Oson Apteka requires authorized access. Configure OSON_APTEKA_AUTHORIZATION or OSON_APTEKA_COOKIE.",
                        exception);
            }
            throw new IllegalStateException(
                    "Oson Apteka request failed with HTTP " + exception.getStatusCode().value(), exception);
        }
    }

    private JsonNode requireItems(JsonNode response, String operation) {
        if (!response.path("succeeded").asBoolean(false)) {
            throw new IllegalStateException(operation + " returned an unsuccessful response");
        }
        JsonNode items = response.path("data").path("items");
        if (!items.isArray()) {
            throw new IllegalStateException(operation + " response contained no item list");
        }
        return items;
    }

    private String productUrl(String slug) {
        return ORIGIN + "/pos-product/" + slug + "?region=ozbekiston-boylab";
    }

    private String openingHours(JsonNode pharmacy) {
        if (pharmacy.path("isFullTimeOpen").asBoolean(false)) {
            return "24/7";
        }
        String open = text(pharmacy, "openTime");
        String close = text(pharmacy, "closedTime");
        String openTime = open == null ? null : open.substring(0, Math.min(5, open.length()));
        String closeTime = close == null ? null : close.substring(0, Math.min(5, close.length()));
        if (openTime == null) {
            return closeTime;
        }
        return closeTime == null ? openTime : openTime + "–" + closeTime;
    }

    private boolean isExpired(String expirationDate) {
        if (expirationDate == null) {
            return false;
        }
        try {
            LocalDate expiry = LocalDate.parse(expirationDate.substring(0, 10));
            return expiry.isBefore(LocalDate.now(OSON_ZONE));
        } catch (DateTimeParseException | IndexOutOfBoundsException exception) {
            throw new IllegalStateException("Oson Apteka returned an invalid product expiration date", exception);
        }
    }

    private OffsetDateTime parseSourceTime(String sourceTime) {
        if (sourceTime == null) {
            throw new IllegalStateException("Oson Apteka returned a pharmacy without a sync time");
        }
        try {
            return OffsetDateTime.parse(sourceTime);
        } catch (DateTimeParseException ignored) {
            try {
                return LocalDateTime.parse(sourceTime).atOffset(ZoneOffset.ofHours(5));
            } catch (DateTimeParseException exception) {
                throw new IllegalStateException("Oson Apteka returned an invalid pharmacy sync time", exception);
            }
        }
    }

    private String joinNonBlank(String... values) {
        return java.util.Arrays.stream(values)
                .filter(value -> value != null && !value.isBlank())
                .collect(java.util.stream.Collectors.joining(", "));
    }

    private String firstText(JsonNode node, String... fields) {
        for (String field : fields) {
            String value = text(node, field);
            if (value != null) {
                return value;
            }
        }
        return null;
    }

    private String text(JsonNode node, String field) {
        JsonNode value = node.path(field);
        return value.isTextual() && !value.asText().isBlank() ? value.asText().trim() : null;
    }

    private BigDecimal decimal(JsonNode value) {
        return value.isNumber() ? value.decimalValue() : null;
    }

    public record ProductOffer(String sourceProductId, OsonAptekaParser.Offer offer) {}

    public static class AuthorizationException extends RuntimeException {
        public AuthorizationException(String message, Throwable cause) {
            super(message, cause);
        }
    }
}
