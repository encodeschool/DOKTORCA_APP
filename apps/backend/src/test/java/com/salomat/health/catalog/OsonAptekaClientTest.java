package com.salomat.health.catalog;

import static org.junit.jupiter.api.Assertions.assertEquals;

import com.fasterxml.jackson.databind.ObjectMapper;
import java.math.BigDecimal;
import java.util.Map;
import org.junit.jupiter.api.Test;

class OsonAptekaClientTest {
    private final ObjectMapper objectMapper = new ObjectMapper();
    private final OsonAptekaClient client = new OsonAptekaClient("", "", "test-agent");

    @Test
    void parsesProductSearchMetadataForLiveCatalogSearch() throws Exception {
        var response = objectMapper.readTree("""
                {
                  "succeeded": true,
                  "data": {
                    "items": [{
                      "slug": "paratsetamol-GT-tab-200mg-10-LaIYbCcblJgzg",
                      "productName": "Парацетамол-GT таб. 200мг №10",
                      "manufacturerName": "Hebei Oriental Pharma IE Corporation",
                      "imageURI": "https://api.osonapteka.uz/media/products/paracetamol.png",
                      "minPrice": 1000.0
                    }]
                  }
                }
                """);

        var products = client.parseProductSearchResponse(response);

        assertEquals(1, products.size());
        assertEquals("paratsetamol-GT-tab-200mg-10-LaIYbCcblJgzg", products.get(0).sourceId());
        assertEquals("Парацетамол-GT таб. 200мг №10", products.get(0).name());
        assertEquals("Hebei Oriental Pharma IE Corporation", products.get(0).manufacturer());
        assertEquals(new BigDecimal("1000.0"), products.get(0).referencePrice());
    }

    @Test
    void parsesPharmacyOffersAndSkipsExpiredStock() throws Exception {
        String slug = "paratsetamol-GT-tab-200mg-10-LaIYbCcblJgzg";
        var product = new OsonAptekaParser.ProductRef(
                slug, "Парацетамол-GT таб. 200мг №10", null, null,
                new BigDecimal("1000"), "https://osonapteka.uz/pos-product/" + slug);
        var response = objectMapper.readTree("""
                {
                  "succeeded": true,
                  "data": {
                    "totalCount": 1,
                    "items": [{
                      "slug": "dilnoza-dental-107712",
                      "name": "Dilnoza Dental",
                      "address": "г. Каган, ул А. Темур, 8",
                      "landmark": "г. Когон, не доезжая комплекс молодости",
                      "openTime": "08:00:00",
                      "closedTime": "23:59:00",
                      "isFullTimeOpen": false,
                      "isOnline": true,
                      "parentRegionName": "Бухара",
                      "regionName": "город Каган",
                      "imageURI": "https://api.osonapteka.uz/media/stores/default.png",
                      "syncedTime": "2026-12-25T13:55:49.873309",
                      "productList": [
                        {
                          "slug": "paratsetamol-GT-tab-200mg-10-LaIYbCcblJgzg",
                          "productName": "Парацетамол-GT таб. 200мг №10",
                          "manufacturerName": "Hebei Oriental Pharma IE Corporation",
                          "price": 1000.0,
                          "expirationDate": "2099-05-01T00:00:00+05:00"
                        },
                        {
                          "slug": "paratsetamol-GT-tab-200mg-10-LaIYbCcblJgzg",
                          "productName": "Expired stock",
                          "price": 900.0,
                          "expirationDate": "2020-05-01T00:00:00+05:00"
                        }
                      ]
                    }]
                  }
                }
                """);

        var offers = client.parseBrowseResponse(response, Map.of(slug, product));

        assertEquals(1, offers.size());
        assertEquals(slug, offers.get(0).sourceProductId());
        assertEquals("Dilnoza Dental", offers.get(0).offer().pharmacyName());
        assertEquals("Бухара, город Каган", offers.get(0).offer().city());
        assertEquals("08:00–23:59", offers.get(0).offer().openingHours());
        assertEquals(new BigDecimal("1000.0"), offers.get(0).offer().price());
        assertEquals("+05:00", offers.get(0).offer().sourceSyncedAt().getOffset().toString());
    }
}
