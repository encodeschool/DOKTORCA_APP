package com.salomat.health.catalog;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;

import java.math.BigDecimal;
import org.junit.jupiter.api.Test;

class OsonAptekaParserTest {
    private final OsonAptekaParser parser = new OsonAptekaParser();

    @Test
    void extractsPublicProductLinksAndDeduplicatesBySourceId() {
        String html = """
                <a href="/pos-product/product-a?region=tashkent">Prices</a>
                <a href="/pos-product/product-a?region=uzbekistan">Prices</a>
                <a href="https://example.com/pos-product/ignored">Ignored</a>
                """;

        var products = parser.parsePopularProducts(html);

        assertEquals(1, products.size());
        assertEquals("product-a", products.get(0).sourceId());
        assertEquals("https://osonapteka.uz/pos-product/product-a?region=ozbekiston-boylab",
                products.get(0).url());
    }

    @Test
    void readsOfferPriceAndPharmacyDetailsFromServerRenderedPage() {
        String html = """
                <html><head><title>Medicine name цены в аптеках всего Узбекистана | Osonapteka.uz</title></head>
                <body><article class="pharmacy-card" id="pharmacy-sample-12">
                  <h3 class="pharmacy-card__name"><a href="/pos/sample-12">Sample pharmacy</a></h3>
                  <p class="pharmacy-card__price">70 089.29 сум</p>
                  <div class="pharmacy-card__location">
                    <p>Tashkent, Mirobod</p><p>Адрес: Example street 12</p><p>Ориентир: Metro</p>
                  </div>
                  <div class="pharmacy-card__meta"><span>08:00 – 23:00</span></div>
                </article></body></html>
                """;

        var product = parser.parseProductPage("medicine-slug", "https://osonapteka.uz/pos-product/medicine-slug", html);

        assertEquals("Medicine name", product.name());
        assertEquals(1, product.offers().size());
        assertEquals("sample-12", product.offers().get(0).pharmacySourceId());
        assertEquals(new BigDecimal("70089.29"), product.offers().get(0).price());
        assertEquals("Example street 12", product.offers().get(0).address());
        assertEquals("08:00 – 23:00", product.offers().get(0).openingHours());
    }

    @Test
    void missingPriceIsNotImportedAsAnOffer() {
        String html = """
                <html><head><title>Medicine name цены в аптеках | Osonapteka.uz</title></head>
                <body><article class="pharmacy-card">
                  <h3 class="pharmacy-card__name"><a href="/pos/sample-12">Sample pharmacy</a></h3>
                  <p class="pharmacy-card__price">Call for price</p>
                </article></body></html>
                """;

        var product = parser.parseProductPage("medicine-slug", "https://osonapteka.uz/pos-product/medicine-slug", html);

        assertEquals(0, product.offers().size());
        assertNull(product.imageUrl());
    }
}
